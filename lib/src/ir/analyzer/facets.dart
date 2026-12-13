/// What object and array facets say, read from them alone: whether they
/// admit an object or array, the values of keys no property declares, and
/// facets compared.
library;

import '../../loader/document.dart';
import '../semantics_ir.dart';
import '../values.dart';

/// The schemas [o] gives the value of [key], a key it declares no property
/// for: those of the patterns it matches, else `additionalProperties`';
/// `null` where Dart cannot read whether a pattern matches it.
List<Node>? othersAt(ObjectFacet o, String key) {
  final matches = [
    for (final (pattern, _) in o.patterns) patternMatches(pattern, key),
  ];
  if (matches.contains(null)) return null;
  return [
    for (final (i, (_, s)) in o.patterns.indexed)
      if (matches[i]!) s,
    if (!matches.contains(true)) ...?o.additional,
  ];
}

/// Whether no object meets [object]: it requires a key it closes the
/// object to, or more keys than it admits.
bool noObject(ObjectFacet object) {
  if (object.closed && !object.allowed!.containsAll(object.required)) {
    return true;
  }
  if (object.required.any(object.forbidden.contains)) return true;
  // Closed beyond its patterns: a key it requires is named.
  if (object.closedBeyondPatterns &&
      object.required.any(
        (k) =>
            !object.properties.containsKey(k) &&
            object.patterns.every((p) => patternMatches(p.$1, k) == false),
      )) {
    return true;
  }
  final keys = object.closed
      ? object.allowed!
      : {...object.properties.keys, ...object.required};
  return object.countsAdmitNone(keys, object.required);
}

/// [object] as it is where its `maxProperties` is 0: closed to every key.
ObjectFacet keyless(ObjectFacet object) {
  if (object.maxProperties != 0) return object;
  return ObjectFacet(
    required: object.required,
    closed: true,
    allowed: const {},
    hasPropertiesKeyword: object.hasPropertiesKeyword,
    forbidden: object.forbidden,
    minProperties: object.minProperties,
    minPropertiesAt: object.minPropertiesAt,
    maxProperties: 0,
    maxPropertiesAt: object.maxPropertiesAt,
    names: object.names,
  );
}

/// Whether the one object [object] admits is `{}`: it requires no key and
/// admits none, closed to every key without patterns, or by
/// `maxProperties: 0`.
bool emptyObjectOnly(ObjectFacet? object) =>
    object != null &&
    object.required.isEmpty &&
    (object.maxProperties == 0 ||
        (object.closed &&
            (object.allowed?.isEmpty ?? true) &&
            object.patterns.isEmpty));

/// Whether [array] admits the empty array alone.
bool emptyArrayOnly(ArrayFacet? array) =>
    array != null &&
    (array.maxItems == 0 || (array.closed && array.prefix.isEmpty));

/// Whether the items [narrow] evaluates are among those [wide] does: of
/// neither are items by position or values left out, and the schemas an
/// item of [narrow] meets (or each it matches one of: [ItemsAnyOf]) are
/// one of those [wide]'s items match one of, by location.
bool itemsAmong(ArrayFacet wide, ArrayFacet narrow) {
  List<List<Node>>? alternatives(ArrayFacet f) {
    if (f.prefix.isNotEmpty || f.within.isNotEmpty || f.contains.isNotEmpty) {
      return null;
    }
    if (f.anyOf.isEmpty) return f.items.isEmpty ? null : [f.items];
    // Without items by position, each item is one of the alternatives.
    if (f.items.isNotEmpty || f.anyOf.length != 1) return null;
    return f.anyOf.single.alternatives;
  }

  bool same(List<Node> p, List<Node> q) =>
      p.length == q.length && p.every((x) => q.any((y) => y.key == x.key));
  final w = alternatives(wide);
  final n = alternatives(narrow);
  if (w == null || n == null) return false;
  return n.every((alt) => w.any((o) => same(alt, o)));
}

/// Whether [a] and [b] say the same of objects but for the value of
/// [key] and whether it is required: the same keys, closed or open alike,
/// and the same schemas of the other properties, with nothing else said
/// of them ([PropertyFacet.plain]).
bool alikeBut(ObjectFacet a, ObjectFacet b, String key) {
  bool sameNodes(List<Node>? x, List<Node>? y) {
    if (x == null || y == null) return x == null && y == null;
    return x.length == y.length && x.every((n) => y.any((o) => o.key == n.key));
  }

  bool sameKeys(Set<String>? x, Set<String>? y) {
    if (x == null || y == null) return x == null && y == null;
    return x.length == y.length && x.containsAll(y);
  }

  if (a.closed != b.closed ||
      a.closedBeyondPatterns != b.closedBeyondPatterns ||
      a.minProperties != b.minProperties ||
      a.maxProperties != b.maxProperties ||
      !sameKeys(a.allowed, b.allowed) ||
      !sameKeys(a.forbidden, b.forbidden) ||
      !sameKeys(a.required.difference({key}), b.required.difference({key})) ||
      !sameNodes(a.additional, b.additional) ||
      !sameNodes(a.unevaluated, b.unevaluated) ||
      !sameNodes(a.names, b.names) ||
      a.patterns.length != b.patterns.length ||
      !sameKeys(a.properties.keys.toSet(), b.properties.keys.toSet())) {
    return false;
  }
  for (var i = 0; i < a.patterns.length; i++) {
    final (p, s) = a.patterns[i];
    final (q, t) = b.patterns[i];
    if (p != q || s.key != t.key) return false;
  }
  for (final MapEntry(key: k, value: p) in a.properties.entries) {
    if (k == key) continue;
    final q = b.properties[k]!;
    if (!p.plain || !q.plain || !sameNodes(p.schemas, q.schemas)) {
      return false;
    }
  }
  return true;
}
