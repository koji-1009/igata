/// The members of a union as its variants: the values a `oneOf` leaves
/// each, what decoding checks of each, the discriminator's values that
/// select each, and the order they decode in.
library;

import '../../loader/document.dart';
import '../../loader/pointer.dart';
import '../analyzer.dart';
import '../nominal_ir.dart';
import '../semantics_ir.dart';
import '../value_sets.dart';
import 'object_keys.dart';
import 'type_relations.dart';
import 'view.dart';

/// Reads the members of unions.
final class Variants(
  /// The analyzer.
  final Analyzer analyzer,

  /// The keys of objects.
  final ObjectKeys keys,
) {
  /// [variants] without the values of a kind two members of a `oneOf` admit
  /// every value of: oneOf admits a value only one member admits, so each is
  /// in neither (of `oneOf: [{required: [a]}, {required: [b]}]`, no string).
  /// A member admits every value of a kind where none of its keywords asks
  /// anything of it (`Listing.admitsEveryOf`). The parts of an
  /// `if` / `then` / `else` are no such members: `if` tells which one a value
  /// is of, though `then` and `else` by themselves may both admit it. A
  /// `oneOf` met with other unions (an `anyOf`, an `if`) leaves them out all
  /// the same. A variant that is of none of its members keeps them: it is of
  /// values the `oneOf` is not asked of, as a string is not of what a key
  /// asks (`dependentSchemas`).
  List<Variant> wholeKindsOut(List<Variant> variants) {
    // The members of each oneOf, by their keys.
    final oneOfs = <String, Map<String, Node>>{};
    // The variants, each with the oneOfs it is of a member of.
    final of = <(Variant, List<String>)>[];
    for (final v in variants) {
      final lists = <String>[];
      for (final m in [v.member, ...v.metWith]) {
        final list = memberPlace(m)?.list;
        if (list != null && list.endsWith('/oneOf')) {
          (oneOfs[list] ??= {})[m.key] = m;
          lists.add(list);
        }
      }
      of.add((v, lists));
    }
    // The kinds two members of each admit every value of.
    final shared = {
      for (final MapEntry(key: list, value: members) in oneOfs.entries)
        list: _wholeInTwo(members.values),
    };
    final left = <Variant>[];
    for (final (v, lists) in of) {
      final kinds = v.info.effectiveKinds;
      var out = lists.fold(0, (kinds, list) => kinds | shared[list]!);
      // No Dart type says the numbers without the integers.
      if (kinds & ~out & Kind.number == Kind.fraction) out &= ~Kind.integer;
      if (kinds & out == 0) {
        left.add(v);
      } else if (kinds & ~out != 0) {
        // A member not split by kind (a reference, a union) loses them:
        // whole kinds, which a Dart type says.
        left.add(
          v.admitting(
            analyzer.restrict(v.info, ValueSet(kinds: Kind.all & ~out))!,
          ),
        );
      }
    }
    return left;
  }

  /// The kinds two of [members] admit every value of.
  int _wholeInTwo(Iterable<Node> members) {
    var one = 0;
    var two = 0;
    for (final m in members) {
      final kinds = analyzer.refuter.listing.wholeKinds(m);
      two |= one & kinds;
      one |= kinds;
    }
    return two;
  }

  /// oneOf admits a value only one member admits. A member that asks
  /// nothing but some keys ([Variant.keys]) does not admit exactly the
  /// objects without one of them. So among such members, of the same values
  /// ([MemberKeys.beside]), each lacks the key another requires where that
  /// is one key; where it is several, a Dart class cannot say that one of
  /// them is missing, and the member stays as it is. One that has all of
  /// another's keys admits nothing. A key left out of [view] is required on
  /// the other side only.
  List<Variant> exclusive(List<Variant> variants, View view) {
    if (variants.where((v) => v.keys != null).length < 2) return variants;
    final names = [
      for (final v in variants)
        v.keys == null
            ? null
            : [
                for (final k in v.keys!.names)
                  if (!keys.leftOut(v.info, k, view)) k,
              ],
    ];
    final out = <Variant>[];
    for (var i = 0; i < variants.length; i++) {
      final v = variants[i];
      final own = names[i];
      if (own == null) {
        out.add(v);
        continue;
      }
      final missing = [
        for (var j = 0; j < variants.length; j++)
          if (j != i &&
              names[j] != null &&
              variants[j].keys!.beside == v.keys!.beside)
            [
              for (final k in names[j]!)
                if (!own.contains(k)) k,
            ],
      ];
      if (missing.any((m) => m.isEmpty)) continue;
      final forbidden = {
        for (final m in missing)
          if (m.length == 1) m.single,
      };
      // `type: object` alone says nothing of keys but what is not there.
      final object =
          v.info.object ??
          (v.info.effectiveKinds & Kind.object != 0 ? ObjectFacet() : null);
      if (forbidden.isEmpty || object == null) {
        out.add(v);
        continue;
      }
      // A named member narrowed is a class of the union's own.
      out.add(
        v.admitting(
          v.info.copyWith(
            object: object.forbidding(forbidden),
            clearAlias: true,
          ),
        ),
      );
    }
    return out;
  }

  /// What decoding checks of a value [info], a member of a union, admits
  /// in [view]: its kinds, the values it lists, and of an object the keys
  /// it requires, fixes, allows and lacks.
  DecodeShape shape(Info info, View view) {
    final kinds = info.effectiveKinds & ~Kind.nul;
    final object = info.object;
    final literals = info.literals;
    if (object == null || kinds & Kind.object == 0) {
      return DecodeShape(
        kinds: kinds,
        literals: literals == null ? null : [for (final v in literals) ?v],
      );
    }
    final inView = keys.inView(info, view).toSet();
    final fixed = <String, Object?>{};
    for (final key in inView) {
      final property = object.properties[key];
      if (property == null || !object.required.contains(key)) continue;
      final p = analyzer.propertyInfo(property);
      final values = p.literals;
      if (values != null && values.length == 1 && values.single != null) {
        fixed[key] = values.single;
      }
    }
    final lacking = keys.forbiddenOf(info);
    return DecodeShape(
      kinds: kinds,
      required: object.required.intersection(inView),
      // A closed object is not closed to the keys it lacks.
      allowed: object.closed ? object.allowed!.difference(lacking) : null,
      fixed: fixed,
      // A closed object rejects them as an open one does.
      forbidden: lacking,
    );
  }

  /// The values of the property [d] names that select [v]: the keys of its
  /// `mapping` that name the member (an inline one by its URI) or the schema
  /// it refers to; and that schema's name under `components/schemas`, which
  /// 3.1 and 3.2 read unless `mapping` has that value, 3.0 where no key of
  /// `mapping` names it.
  List<String> discriminatorValues(Discriminator? d, Variant v) {
    if (d == null) return const [];
    final document = analyzer.document;
    final target = v.info.alias ?? _aliasOf(v);
    final values = [
      for (final entry in d.mapping.entries)
        if (namesMember(entry.value, v)) entry.key,
    ];
    if (target == null) return values;
    // `#/components/schemas/Cat` in the document is `Cat`.
    final tokens = target.pointer.split('/');
    if (target.file == document.main &&
        tokens.length == 4 &&
        tokens[1] == 'components' &&
        tokens[2] == 'schemas') {
      final name = unescapeToken(tokens[3]);
      if (document.version.isJsonSchema
          ? !d.mapping.containsKey(name)
          : values.isEmpty) {
        values.add(name);
      }
    }
    return values;
  }

  /// Whether [schema], which a discriminator names, is the member of [v] or
  /// the schema it refers to.
  bool namesMember(Node? schema, Variant v) =>
      schema != null &&
      (schema.key == v.member.key ||
          schema.key == (v.info.alias ?? _aliasOf(v))?.key);

  /// The schema the member of [v] refers to, where it is a `$ref` with
  /// keywords beside it (no alias then). `null` where [v] has no objects,
  /// the values a discriminator names: those of other kinds beside a union a
  /// key asks for (`dependentSchemas`) have the schema they are in as theirs.
  Node? _aliasOf(Variant v) {
    if (v.info.effectiveKinds & Kind.object == 0) return null;
    final ref = v.member.map?[r'$ref'];
    if (ref is! String) return null;
    return analyzer.document.resolve(v.member, ref);
  }

  /// Warns of each of [variants], a `oneOf`'s, that decodes only where one
  /// before it does not: what decoding checks of them is alike, and the
  /// discriminator does not tell them apart.
  void warnAlike(List<VariantDecl> variants) {
    for (var i = 0; i < variants.length; i++) {
      for (var j = 0; j < i; j++) {
        final a = variants[j];
        final b = variants[i];
        // The discriminator tells them apart: each has values of it, or
        // one has and the other takes the values it does not list.
        bool named(VariantDecl v) =>
            v.discriminatorValues.isNotEmpty || v.discriminatorDefault;
        if (named(a) && named(b)) continue;
        if (a.shape.within(b.shape) &&
            b.shape.within(a.shape) &&
            a.shape.kinds & Kind.object != 0 &&
            a.shape.literals == null) {
          analyzer.document.diagnostics.warn(
            b.at,
            'decoded as ${b.name} only where ${a.at} does not decode: the '
            'keys and values Dart checks do not tell them apart',
          );
        }
      }
    }
  }
}

/// [v], a member of a union, as a member of each kind it admits where it
/// admits several and is no union nor named schema: a value is of one
/// kind, so they admit none in common. `null` is a member of its own.
List<Variant> ofEachKind(Variant v) {
  final info = v.info;
  if (info.union != null || info.alias != null || info.literals != null) {
    return [v];
  }
  final effective = info.effectiveKinds;
  final kinds = effective & ~Kind.nul;
  // Of every kind, it is any value but where it says what its objects or
  // arrays are.
  if (kinds == Kind.all & ~Kind.nul &&
      (info.object?.isEmpty ?? true) &&
      info.array == null) {
    return [v];
  }
  final parts = [
    for (final k in const [
      Kind.object,
      Kind.array,
      Kind.string,
      Kind.number,
      Kind.boolean,
    ])
      if (kinds & k != 0) kinds & k,
  ];
  // null is a part of its own, which a oneOf keeps where it leaves out the
  // others.
  if (effective & Kind.nul != 0) parts.add(Kind.nul);
  if (parts.length < 2) return [v];
  return [
    for (var i = 0; i < parts.length; i++)
      Variant(
        v.member,
        info.copyWith(kinds: parts[i], said: true),
        keys: parts[i] == Kind.object ? v.keys : null,
        metWith: v.metWith,
      ),
  ];
}

/// What every value one of [shapes] decodes has, the shapes of the
/// variants of a union that is a variant of another: its kinds, the keys
/// each requires, the values each fixes alike, the keys none allows past
/// those any does, and those each lacks. No values listed: members that
/// only list values are one enum, not a union.
DecodeShape commonShape(List<DecodeShape> shapes) {
  var kinds = 0;
  Set<String>? required;
  Map<String, Object?>? fixed;
  Set<String>? allowed = {};
  Set<String>? forbidden;
  for (final s in shapes) {
    kinds |= s.kinds;
    required = required == null
        ? {...s.required}
        : required.intersection(s.required);
    fixed = fixed == null
        ? {...s.fixed}
        : {
            for (final MapEntry(:key, :value) in fixed.entries)
              if (s.fixed.containsKey(key) && jsonEquals(s.fixed[key], value))
                key: value,
          };
    final a = s.allowed;
    allowed = allowed == null || a == null ? null : {...allowed, ...a};
    forbidden = forbidden == null
        ? {...s.forbidden}
        : forbidden.intersection(s.forbidden);
  }
  return DecodeShape(
    kinds: kinds,
    required: required ?? const {},
    allowed: allowed,
    fixed: fixed ?? const {},
    forbidden: forbidden ?? const {},
  );
}

/// Whether a value may be tried as two variants of [union] that both hold
/// values of [union]: of one kind, and not told apart by their keys, or one
/// the discriminator names, which is tried whatever its keys are.
bool holdsItselfTwice(UnionDecl union) {
  final values = {for (final v in union.variants) ...v.discriminatorValues};
  // Whether an object the discriminator names [v] for may be of [w]'s keys.
  bool named(VariantDecl v, VariantDecl w) {
    final value = w.shape.fixed[union.discriminator];
    return value == null
        ? v.discriminatorValues.isNotEmpty || v.discriminatorDefault
        : v.discriminatorValues.contains(value) ||
              v.discriminatorDefault && !values.contains(value);
  }

  return const [Kind.object, Kind.array].any((kind) {
    bool together(VariantDecl v, VariantDecl w) =>
        !identical(v, w) &&
        (kind != Kind.object ||
            !v.shape.apart(w.shape) ||
            named(v, w) ||
            named(w, v));
    final ofKind = [
      for (final v in union.variants)
        if (v.shape.kinds & kind != 0) v,
    ];
    final holding = [
      for (final v in ofKind)
        if (ofKind.any((w) => together(v, w)) && holds(v.type, union)) v,
    ];
    return holding.any((v) => holding.any((w) => together(v, w)));
  });
}

/// [variants] with each before those it is within, else in document
/// order.
List<VariantDecl> bySpecificity(List<VariantDecl> variants) {
  final out = <VariantDecl>[];
  final left = [...variants];
  while (left.isNotEmpty) {
    // The first one no other remaining one is strictly within: there is
    // one, as being within is reflexive and transitive.
    final next = left.firstWhere(
      (v) => !left.any(
        (w) =>
            !identical(w, v) &&
            w.shape.within(v.shape) &&
            !v.shape.within(w.shape),
      ),
    );
    out.add(next);
    left.remove(next);
  }
  return out;
}
