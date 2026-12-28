/// What [Info]s become without reading a schema: unions of them, them with
/// or without `null`, and them compared.
library;

import '../../loader/document.dart';
import '../semantics_ir.dart';
import '../values.dart';

/// The union at [node] of [variants], documented by [doc], and by the one
/// variant that admits a value but `null` where [doc] lacks something.
Info unionInfo(
  Node node,
  List<Variant> variants,
  bool exactlyOne,
  Discriminator? discriminator, {
  Doc doc = Doc.none,
  bool readOnly = false,
  bool writeOnly = false,
  bool passes = false,
}) {
  final valued = [
    for (final v in variants)
      if (v.info.effectiveKinds & ~Kind.nul != 0) v,
  ];
  return Info(
    node: node,
    kinds: variants.fold(0, (k, v) => k | v.info.effectiveKinds),
    said: true,
    union: UnionFacet(
      variants,
      exactlyOne: exactlyOne,
      discriminator: discriminator,
      passes: passes,
    ),
    doc: valued.length == 1 ? doc.orElse(valued.single.info.doc) : doc,
    readOnly: readOnly,
    writeOnly: writeOnly,
    constraint: true,
  );
}

/// [whole] with the values of [variants] alone, the parts of it left
/// ([never] where none is): the one left with what [whole] says of itself,
/// or their union at [node].
Info partsLeft(
  Node node,
  Info whole,
  List<Variant> variants,
  bool exactlyOne,
  Discriminator? discriminator, {
  bool passes = false,
}) {
  if (variants.isEmpty) return never(whole);
  if (variants.length == 1) {
    final single = variants.single.info;
    return single.copyWith(
      doc: whole.doc.orElse(single.doc),
      readOnly: whole.readOnly || single.readOnly,
      writeOnly: whole.writeOnly || single.writeOnly,
    );
  }
  return unionInfo(
    node,
    variants,
    exactlyOne,
    discriminator,
    doc: whole.doc,
    readOnly: whole.readOnly,
    writeOnly: whole.writeOnly,
    passes: passes,
  );
}

/// [whole] admitting no value: what it says of itself, with no kind.
Info never(Info whole) => Info(
  node: whole.node,
  kinds: 0,
  said: true,
  doc: whole.doc,
  readOnly: whole.readOnly,
  writeOnly: whole.writeOnly,
  constraint: true,
);

/// [info] without the listed values [dropped] says.
Info leaving(Info info, bool Function(Object? value) dropped) {
  final union = info.union;
  if (union != null) {
    final kept = <Variant>[];
    for (final v in union.variants) {
      final left = leaving(v.info, dropped);
      if (!left.isNever) kept.add(v.admitting(left));
    }
    if (kept.isEmpty) {
      return Info(node: info.node, kinds: 0, said: true, constraint: true);
    }
    if (kept.length == 1) {
      return kept.single.info.copyWith(
        doc: info.doc.orElse(kept.single.info.doc),
      );
    }
    return unionInfo(
      info.node,
      kept,
      union.exactlyOne,
      union.discriminator,
      doc: info.doc,
      readOnly: info.readOnly,
      writeOnly: info.writeOnly,
      passes: union.passes,
    );
  }
  final literals = info.literals;
  if (literals == null) return info;
  final left = [
    for (final v in literals)
      if (v == null || !dropped(v)) v,
  ];
  if (left.isEmpty) {
    return Info(node: info.node, kinds: 0, said: true, constraint: true);
  }
  return info.copyWith(literals: left, clearAlias: true);
}

/// Whether [info] says its kinds: `type`, `const` / `enum` in it, or a
/// union whose values of other kinds do not pass it.
bool says(Info info) {
  final union = info.union;
  return union == null ? info.said : !union.passes;
}

/// [info] admitting `null` too: 3.0's `nullable: true` read as "this schema
/// or null".
Info addNull(Info info) {
  final literals = info.literals;
  if (info.union != null) {
    final variants = info.union!.variants;
    if (variants.any((v) => v.info.admitsNull)) return info;
    return unionInfo(
      info.node,
      [
        ...variants,
        Variant(
          info.node,
          Info(node: info.node, kinds: Kind.nul, said: true, constraint: true),
        ),
      ],
      info.union!.exactlyOne,
      info.union!.discriminator,
      doc: info.doc,
      readOnly: info.readOnly,
      writeOnly: info.writeOnly,
      passes: info.union!.passes,
    ).copyWith(alias: info.alias, clearAlias: info.alias == null);
  }
  return info.copyWith(
    kinds: info.effectiveKinds | Kind.nul,
    said: true,
    literals: literals == null || literals.contains(null)
        ? literals
        : [...literals, null],
    constraint: true,
  );
}

/// [info] without `null` (the same schema otherwise: [Info.meets] kept).
Info withoutNull(Info info) {
  final union = info.union;
  if (union != null) {
    return info.copyWith(
      kinds: info.kinds & ~Kind.nul,
      meets: info.meets,
      union: UnionFacet(
        [
          for (final v in union.variants)
            if (v.info.effectiveKinds & ~Kind.nul != 0)
              v.info.admitsNull ? v.admitting(withoutNull(v.info)) : v,
        ],
        exactlyOne: union.exactlyOne,
        discriminator: union.discriminator,
        passes: union.passes,
      ),
    );
  }
  final literals = info.literals;
  return info.copyWith(
    kinds: info.effectiveKinds & ~Kind.nul,
    said: true,
    literals: literals == null ? null : [for (final v in literals) ?v],
    meets: info.meets,
  );
}

/// Whether two members of an anyOf that admit objects evaluate keys
/// apart: each evaluates a key the other does not, so that of an object
/// both admit, neither evaluates every key they do together. (Where the
/// keys one evaluates are among another's, an object both admit is the
/// other's, with the keys it evaluates.)
bool evaluateApart(List<Variant> variants) {
  final objects = [
    for (final v in variants)
      if (v.info.effectiveKinds & Kind.object != 0) _evaluation(v.info),
  ];
  for (var i = 0; i < objects.length; i++) {
    for (var j = i + 1; j < objects.length; j++) {
      if (_beyond(objects[i], objects[j]) && _beyond(objects[j], objects[i])) {
        return true;
      }
    }
  }
  return false;
}

/// The keys [info] evaluates: those its properties name, those its
/// patterns match, or every key.
({Set<String> keys, Set<String> patterns, bool all}) _evaluation(Info info) {
  final union = info.union;
  if (union != null) {
    final keys = <String>{};
    final patterns = <String>{};
    var all = false;
    for (final v in union.variants) {
      final e = _evaluation(v.info);
      keys.addAll(e.keys);
      patterns.addAll(e.patterns);
      all = all || e.all;
    }
    return (keys: keys, patterns: patterns, all: all);
  }
  final object = info.object;
  if (object == null) return (keys: const {}, patterns: const {}, all: false);
  return (
    keys: object.properties.keys.toSet(),
    patterns: {for (final (p, _) in object.patterns) p},
    all: object.evaluatesAll,
  );
}

/// Whether [a] evaluates a key [b] does not.
bool _beyond(
  ({Set<String> keys, Set<String> patterns, bool all}) a,
  ({Set<String> keys, Set<String> patterns, bool all}) b,
) {
  if (b.all) return false;
  if (a.all || !b.patterns.containsAll(a.patterns)) return true;
  return a.keys.any(
    (k) =>
        !b.keys.contains(k) &&
        !b.patterns.any((p) => patternMatches(p, k) == true),
  );
}

/// Whether [info], a part of an `if` / `then` / `else`, admits objects and
/// no value of another kind but `null`, without listing them: a class, or
/// a union of them, where the parts are told apart.
bool objectsAlone(Info info) =>
    info.literals == null && info.effectiveKinds & ~Kind.nul == Kind.object;

/// Whether [a] and [b], the parts of an `if` / `then` / `else`, are lists
/// of one Dart list type: of the same kinds, lists alone (or `null`), one of
/// the empty array alone, or both of the same items ([sameItems]). Of a
/// union, as an `if` in a part makes, each member.
bool listsMerge(Info a, Info b) {
  if (a.union case final union?) {
    return union.variants.every((v) => listsMerge(v.info, b));
  }
  if (b.union != null) return listsMerge(b, a);
  bool lists(Info i) =>
      i.literals == null &&
      i.array != null &&
      (i.effectiveKinds == Kind.array ||
          i.effectiveKinds == Kind.array | Kind.nul);
  if (!lists(a) || !lists(b) || a.effectiveKinds != b.effectiveKinds) {
    return false;
  }
  final x = a.array!;
  final y = b.array!;
  return emptyArrayOnly(x) || emptyArrayOnly(y) || sameItems(x, y);
}

/// Whether [a] and [b] say the same kinds and list the same values: as
/// unions, member by member.
bool sameSaid(Info a, Info b) {
  final p = a.union;
  final q = b.union;
  if (p != null || q != null) {
    if (p == null || q == null || p.variants.length != q.variants.length) {
      return false;
    }
    for (var i = 0; i < p.variants.length; i++) {
      if (!sameSaid(p.variants[i].info, q.variants[i].info)) return false;
    }
    return true;
  }
  final x = a.literals;
  final y = b.literals;
  if (x == null || y == null) return x == null && y == null;
  return x.length == y.length && x.every((v) => y.any((w) => jsonEquals(v, w)));
}
