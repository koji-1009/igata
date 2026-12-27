/// The members of a union as its variants: the values a `oneOf` leaves
/// each, what decoding checks of each, the discriminator's values that
/// select each, and the order they decode in.
library;

import '../../loader/document.dart';
import '../../loader/pointer.dart';
import '../analyzer.dart';
import '../analyzer/infos.dart';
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
  /// anything of it (`Listing.admitsEveryOf`). The values of one `$ref`
  /// beside which two members ask keys are in neither of those two, for the
  /// kinds both pass (`passedByBoth`). The parts of an
  /// `if` / `then` / `else` are no such members: `if` tells which one a value
  /// is of, though `then` and `else` by themselves may both admit it. A
  /// `oneOf` met with other unions (an `anyOf`, an `if`) leaves them out all
  /// the same. A variant that is of none of its members keeps them: it is of
  /// values the `oneOf` is not asked of, as a string is not of what a key
  /// asks (`dependentSchemas`).
  List<Variant> wholeKindsOut(List<Variant> variants) {
    // The members of each oneOf, by their keys.
    final oneOfs = <String, Map<String, Node>>{};
    // What those that ask only keys ask, by the same.
    final asking = <String, MemberKeys>{};
    // The variants, each with the oneOfs it is of a member of.
    final of = <(Variant, List<String>)>[];
    for (final v in variants) {
      final lists = <String>[];
      for (final (m, asked) in v.members) {
        final list = memberPlace(m)?.list;
        if (list != null && list.endsWith('/oneOf')) {
          (oneOfs[list] ??= {})[m.key] = m;
          if (asked != null) asking[m.key] = asked;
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
    // The kinds of which another member of the same oneOf admits what the
    // one at [member] does.
    int passed(Node member) {
      final own = asking[member.key];
      if (own == null) return 0;
      final others = oneOfs[memberPlace(member)!.list]!.keys;
      return [
        for (final other in others)
          if (other != member.key) ?asking[other],
      ].fold(0, (kinds, other) => kinds | analyzer.passedByBoth(own, other));
    }

    final left = <Variant>[];
    for (final (v, lists) in of) {
      final kinds = v.info.effectiveKinds;
      var out = lists.fold(0, (kinds, list) => kinds | shared[list]!);
      for (final (m, _) in v.members) {
        out |= passed(m);
      }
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
  /// another's keys admits nothing, nor does one that requires, by the schemas
  /// it is met with, a key it lacks. Where the `oneOf` is met with other
  /// unions, each variant is of a member of each. A key left out of [view] is
  /// required on the other side only.
  List<Variant> exclusive(List<Variant> variants, View view) {
    // The members that ask only keys, by theirs: what they ask, of which
    // values, and the oneOf they are of.
    final asking = <String, ({String of, Iterable<String> names})>{};
    for (final v in variants) {
      for (final (m, asked) in v.members) {
        if (asked == null) continue;
        asking[m.key] ??= (
          of: '${memberPlace(m)!.list} ${asked.beside}',
          names: asked.names,
        );
      }
    }
    if (asking.length < 2) return variants;
    return [
      for (final v in variants)
        if (_apart(v.info, [
              for (final (m, asked) in v.members)
                // Not of its values of other kinds, which it asks no key of.
                if (asked == null ? null : asking[m.key] case final own?)
                  for (final MapEntry(:key, value: other) in asking.entries)
                    if (key != m.key && other.of == own.of)
                      {...other.names}..removeAll(own.names),
            ], view)
            case final left when !left.isNever)
          v.admitting(left),
    ];
  }

  /// [info] without the objects that have, for one of [others], every key of
  /// it that [view] has: of a union, each of its variants, as which key is
  /// left out of [view] is said by what each is of besides (3.1 and 3.2 leave
  /// out none that is required). What is no object passes the keys, so that
  /// it is of both members where both admit it, which [wholeKindsOut] and
  /// `withoutShared` say.
  Info _apart(Info info, List<Set<String>> others, View view) {
    if (info.union case final union?) {
      final apart = [
        for (final v in union.variants) (v, _apart(v.info, others, view)),
      ];
      // One it leaves as it is keeps its declaration.
      if (apart.every((v) => identical(v.$2, v.$1.info))) return info;
      return partsLeft(
        info.node,
        info,
        [
          for (final (v, left) in apart)
            if (!left.isNever) v.admitting(left),
        ],
        union.exactlyOne,
        union.discriminator,
        passes: union.passes,
      );
    }
    if (info.effectiveKinds & Kind.object == 0) return info;
    final names = <String>{};
    for (final other in others) {
      final asked = [
        for (final k in other)
          if (!analyzer.requires(info, k) &&
              (analyzer.document.version.isJsonSchema ||
                  !keys.leftOut(info, k, view)))
            k,
      ];
      if (asked.isEmpty) return never(info);
      if (asked.length == 1) names.add(asked.single);
    }
    if (names.isEmpty) return info;
    // `type: object` alone says nothing of keys but what is not there.
    final left = (info.object ?? ObjectFacet()).forbidding(names);
    final kinds = info.effectiveKinds;
    // A named member narrowed is a class of the union's own.
    return info.copyWith(
      kinds: noObject(left) ? kinds & ~Kind.object : kinds,
      object: left,
      clearAlias: true,
    );
  }

  /// What decoding checks of a value [info], a member of a union, admits
  /// in [view]: its kinds, the values it lists, and of an object the keys
  /// it requires, fixes, allows and lacks.
  DecodeShape shape(Info info, View view) {
    if (info.union case final union?) {
      return commonShape([
        for (final v in union.variants)
          if (v.info.effectiveKinds & ~Kind.nul != 0) shape(v.info, view),
      ]);
    }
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
    final member = d?.memberOf(v);
    if (d == null || member == null) return const [];
    final document = analyzer.document;
    final target = _aliasOf(member, v);
    final values = [
      for (final entry in d.mapping.entries)
        if (_named(entry.value, member, v)) entry.key,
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

  /// Whether the `defaultMapping` of [d] names [v].
  bool isDefault(Discriminator? d, Variant v) {
    final schema = d?.defaultMapping;
    final member = d?.memberOf(v);
    return schema != null && member != null && _named(schema, member, v);
  }

  /// Whether [schema], which a discriminator names, is [member], that of
  /// [v], or the schema it refers to.
  bool _named(Node schema, Node member, Variant v) =>
      schema.key == member.key || schema.key == _aliasOf(member, v)?.key;

  /// The schema [member], that of [v], refers to, with or without keywords
  /// beside its `$ref`: not that of a class [v] has the type of by what the
  /// member is met with. A `$ref` with keywords beside it names none where
  /// [v] has no objects, the values a discriminator names.
  Node? _aliasOf(Node member, Variant v) {
    final alias = analyzer.analyze(member).alias;
    final ref = member.map?[r'$ref'];
    if (alias != null ||
        ref is! String ||
        v.info.effectiveKinds & Kind.object == 0) {
      return alias;
    }
    return analyzer.document.resolve(member, ref);
  }

  /// Warns of each of [variants], a `oneOf`'s, that decodes only where one
  /// before it does not: what decoding checks of them is alike, and the
  /// discriminator does not tell them apart.
  void warnAlike(List<VariantDecl> variants) {
    for (var i = 0; i < variants.length; i++) {
      for (var j = 0; j < i; j++) {
        final a = variants[j];
        final b = variants[i];
        // The discriminator tells them apart: each has values of its own,
        // or one has and the other takes the values it does not list.
        bool named(VariantDecl v) =>
            v.discriminatorValues.isNotEmpty || v.discriminatorDefault;
        if (named(a) &&
            named(b) &&
            !a.discriminatorValues.any(b.discriminatorValues.contains)) {
          continue;
        }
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
  if (info.union case final union?) {
    final parts = _splitByKind(v, union);
    if (parts.length > 1) {
      return [
        for (final p in parts)
          ...ofEachKind(
            Variant(
              v.member,
              p.copyWith(doc: p.doc.orElse(info.doc)),
              keys: p.effectiveKinds & Kind.object != 0 ? v.keys : null,
              metWith: v.metWith,
            ),
          ),
      ];
    }
  }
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
        metWith: [
          for (final (m, keys) in v.metWith)
            (m, parts[i] == Kind.object ? keys : null),
        ],
      ),
  ];
}

/// The parts of [union], what the member [v] of a union admits, by its own
/// kinds: its objects, which `dependentRequired` or `dependentSchemas` in it
/// reads apart, or the one boolean left of it, and its values of the others.
/// What a oneOf or anyOf in it lists, or an if in it reads, is one part, a
/// union, before the others.
List<Info> _splitByKind(Variant v, UnionFacet union) {
  if (v.info.alias != null) return const [];
  final own = {v.member.key, v.info.node.key};
  bool listed(Node member) =>
      !own.contains(member.key) &&
      (memberPlace(member) != null ||
          const ['/if', '/then', '/else'].any(member.key.endsWith));
  Info joined(List<Variant> parts) => partsLeft(
    v.info.node,
    v.info,
    parts,
    union.exactlyOne,
    union.discriminator,
    passes: union.passes,
  );
  final together = [
    for (final p in union.variants)
      if (listed(p.member)) p,
  ];
  final byKind = <int, List<Variant>>{};
  for (final p in union.variants) {
    if (listed(p.member)) continue;
    for (final one in ofEachKind(p)) {
      byKind.putIfAbsent(one.info.effectiveKinds, () => []).add(one);
    }
  }
  return [
    if (together.isNotEmpty) joined(together),
    for (final alike in byKind.values) joined(alike),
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
  // Those each is strictly within, and how many not taken yet are so in each.
  final around = [
    for (final v in variants)
      [
        for (final (i, w) in variants.indexed)
          if (v.shape.within(w.shape) && !w.shape.within(v.shape)) i,
      ],
  ];
  final inside = List.filled(variants.length, 0);
  for (final i in around.expand((outer) => outer)) {
    inside[i]++;
  }
  return [
    for (var n = 0; n < variants.length; n++)
      () {
        // The first one no other remaining one is strictly within: there is
        // one, as being within is reflexive and transitive.
        final next = inside.indexOf(0);
        inside[next] = -1;
        for (final i in around[next]) {
          inside[i]--;
        }
        return variants[next];
      }(),
  ];
}
