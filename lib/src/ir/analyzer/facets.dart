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

/// The object facet of the objects both [a] and [b] admit.
ObjectFacet mergeObjects(ObjectFacet a, ObjectFacet b) {
  final properties = <String, PropertyFacet>{};
  void add(String key, PropertyFacet facet) {
    final existing = properties[key];
    properties[key] = existing == null ? facet : existing.meet(facet);
  }

  // A key one declares has the value the other gives the keys it does
  // not ([othersAt]); one whose pattern Dart cannot read gives it none.
  for (final entry in a.properties.entries) {
    add(entry.key, entry.value);
    if (!b.properties.containsKey(entry.key)) {
      add(entry.key, PropertyFacet(othersAt(b, entry.key) ?? const []));
    }
  }
  for (final entry in b.properties.entries) {
    add(entry.key, entry.value);
    if (!a.properties.containsKey(entry.key)) {
      add(entry.key, PropertyFacet(othersAt(a, entry.key) ?? const []));
    }
  }
  final closed = a.closed || b.closed;
  Set<String>? allowed;
  if (a.closed && b.closed) {
    allowed = a.allowed!.intersection(b.allowed!);
  } else if (a.closed) {
    allowed = a.allowed;
  } else if (b.closed) {
    allowed = b.allowed;
  }
  if (allowed != null) {
    final keep = allowed;
    properties.removeWhere((name, _) => !keep.contains(name));
  }
  // One closed beyond its patterns admits no key the other declares that
  // it names in neither.
  final forbidden = {...a.forbidden, ...b.forbidden};
  for (final o in [a, b]) {
    if (!o.closedBeyondPatterns) continue;
    for (final key in [...properties.keys]) {
      if (o.properties.containsKey(key) ||
          o.patterns.any((p) => patternMatches(p.$1, key) != false)) {
        continue;
      }
      properties.remove(key);
      forbidden.add(key);
    }
  }
  final additional = a.additional == null && b.additional == null
      ? null
      : [...?a.additional, ...?b.additional];
  // A key one's pattern matches has the value the other's
  // `additionalProperties` gives it where the other has no pattern (one
  // it has may match the key too, which Dart cannot tell).
  final patterns = <(String, Node)>[];
  void addPattern(String pattern, Node s) {
    if (!patterns.any((e) => e.$1 == pattern && e.$2.key == s.key)) {
      patterns.add((pattern, s));
    }
  }

  for (final (o, other) in [(a, b), (b, a)]) {
    for (final (pattern, s) in o.patterns) {
      addPattern(pattern, s);
      if (other.patterns.isEmpty) {
        for (final x in other.additional ?? const <Node>[]) {
          addPattern(pattern, x);
        }
      }
    }
  }
  // Of a count both say, the one that admits fewest objects, and where it
  // is said: the first's where they are alike.
  final aMin = a.minProperties;
  final bMin = b.minProperties;
  final minOfB = bMin != null && (aMin == null || bMin > aMin);
  final aMax = a.maxProperties;
  final bMax = b.maxProperties;
  final maxOfB = bMax != null && (aMax == null || bMax < aMax);
  return keyless(
    ObjectFacet(
      properties: properties,
      required: {...a.required, ...b.required},
      additional: closed ? null : additional,
      // The `unevaluatedProperties` of [a] types the keys [b] evaluates
      // none of ([b] has its own in [ObjectFacet.additional] already).
      unevaluated: closed || b.evaluatesAll ? null : a.unevaluated,
      closed: closed,
      allowed: allowed,
      patterns: patterns,
      closedBeyondPatterns: a.closedBeyondPatterns || b.closedBeyondPatterns,
      hasPropertiesKeyword: a.hasPropertiesKeyword || b.hasPropertiesKeyword,
      forbidden: forbidden,
      minProperties: minOfB ? bMin : aMin,
      minPropertiesAt: minOfB ? b.minPropertiesAt : a.minPropertiesAt,
      maxProperties: maxOfB ? bMax : aMax,
      maxPropertiesAt: maxOfB ? b.maxPropertiesAt : a.maxPropertiesAt,
      names: [...a.names, ...b.names],
    ),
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
