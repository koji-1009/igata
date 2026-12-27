/// What a schema says of objects: its properties, the other keys, the keys
/// it requires or forbids, and what its counts say of which keys are there;
/// and what object facets say read from them alone: whether they admit an
/// object, the values of keys no property declares, and facets met and
/// compared.
library;

import '../../loader/document.dart';
import '../analyzer/keywords.dart';
import '../value_sets.dart';
import '../values.dart';
import 'array_facet.dart';

/// The schemas of one property, met.
final class PropertyFacet(
  /// Every schema that applies to the property's value; of a facet of
  /// [parts], those of the first.
  final List<Node> schemas, {

  /// The values the property's value is among beside what [schemas] (or
  /// [parts]) say, each with where that is said: what a `not` or an `if`
  /// leaves of it (`Analyzer.restrict`).
  final List<(ValueSet, Node)> within = const [],

  /// Where the value is that of one of several parts, those parts, in
  /// their order (the parts of an `if` / `then` / `else` that differ in
  /// this property alone); `null` for a facet of [schemas] alone.
  final List<PropertyFacet>? parts,
}) {
  /// Whether [schemas] alone say the value.
  bool get plain => within.isEmpty && parts == null;

  /// This facet and [other] met: the schemas of both, among the values
  /// both leave, in each of their parts (a facet of parts leaves its own
  /// [within] out, which admits more values then).
  PropertyFacet meet(PropertyFacet other) {
    final mine = parts;
    final theirs = other.parts;
    if (mine != null || theirs != null) {
      final met = [
        for (final a in mine ?? [this])
          for (final b in theirs ?? [other]) a.meet(b),
      ];
      return PropertyFacet(met.first.schemas, parts: met);
    }
    return PropertyFacet(
      [
        ...schemas,
        for (final s in other.schemas)
          if (!schemas.any((t) => t.scopedKey == s.scopedKey)) s,
      ],
      within: [...within, ...other.within],
    );
  }

  /// This facet with its value among those of [set] too, as [at] says.
  PropertyFacet restricted(ValueSet set, Node at) =>
      PropertyFacet(schemas, within: [...within, (set, at)], parts: parts);
}

/// Where a schema is, and the keys it declares ([ObjectFacet.conditional],
/// [ArrayFacet.conditional]), each with what is said of its value: nothing of
/// one it only requires. Those inside the values of other keys and inside
/// items are what its `others` say of objects and its `arrays` of arrays.
typedef ConditionalKeys = ({
  Node at,
  Map<String, List<PropertyFacet>> keys,
  List<ObjectFacet> others,
  List<ArrayFacet> arrays,
});

/// What the schemas [conditional] say of the value of the property [key].
List<PropertyFacet> saidOfKey(List<ConditionalKeys> conditional, String key) =>
    [
      for (final s in conditional) ...[
        ...?s.keys[key],
        for (final o in s.others)
          if (!o.properties.containsKey(key))
            if (othersAt(o, key) case final schemas? when schemas.isNotEmpty)
              PropertyFacet(schemas),
      ],
    ];

/// What the schemas [conditional] say of the values of the keys that
/// [object] neither declares nor requires, whichever of them each says it of.
List<PropertyFacet> saidOfOthers(
  List<ConditionalKeys> conditional,
  ObjectFacet object,
) => [
  for (final s in conditional) ...[
    for (final MapEntry(:key, :value) in s.keys.entries)
      if (!object.properties.containsKey(key) && !object.required.contains(key))
        ...value,
    for (final o in s.others) ...[
      if (o.additional case final schemas? when schemas.isNotEmpty)
        PropertyFacet(schemas),
      for (final (_, schema) in o.patterns) PropertyFacet([schema]),
    ],
  ],
];

/// What the schemas [conditional] say of the item at [index] of the arrays of
/// [array], or of those past its prefix where that is `null`.
List<PropertyFacet> saidOfItem(
  List<ConditionalKeys> conditional,
  ArrayFacet array,
  int? index,
) => [
  for (final s in conditional)
    for (final a in s.arrays)
      for (final schemas in [
        if (index == null) ...a.prefix.skip(array.prefix.length),
        if (index != null && index < a.prefix.length)
          a.prefix[index]
        else
          a.items,
      ])
        if (schemas.isNotEmpty) PropertyFacet(schemas),
];

/// What a schema says of objects.
final class ObjectFacet({
  Map<String, PropertyFacet>? properties,
  Set<String>? required,

  /// Schemas every other key's value meets (`additionalProperties`), or
  /// `null` when other keys may have any value.
  final List<Node>? additional,

  /// While the parts of the schema that says it are met: the schemas of
  /// its `unevaluatedProperties`, which the values of the keys none of its
  /// parts evaluates meet (none where it admits every value). Then they are
  /// [additional] (`Analyzer._evaluated`): to the schemas it is met with,
  /// it evaluates every key.
  final List<Node>? unevaluated,

  /// Whether an `unevaluatedProperties` that is ignored, as which keys are
  /// left to it depends on the value, evaluates every key all the same.
  final bool evaluatesRest = false,

  /// Whether keys other than [allowed] are forbidden.
  final bool closed = false,

  /// When [closed]: the keys allowed.
  final Set<String>? allowed,

  /// `patternProperties`: patterns and their schemas.
  final List<(String, Node)> patterns = const [],

  /// Whether keys that no property and no pattern names are forbidden
  /// (`additionalProperties: false` beside `patternProperties`): the other
  /// keys' values are those the patterns give.
  final bool closedBeyondPatterns = false,

  /// Whether `properties` was written (even empty).
  final bool hasPropertiesKeyword = false,

  /// Keys no object has: those other members of a `oneOf` require (see
  /// `Lowering`).
  final Set<String> forbidden = const {},

  /// `minProperties`: the fewest keys an object has.
  final int? minProperties,

  /// Where [minProperties] is said: the keyword, set with it.
  final Node? minPropertiesAt,

  /// `maxProperties`: the most keys an object has.
  final int? maxProperties,

  /// Where [maxProperties] is said: the keyword, set with it.
  final Node? maxPropertiesAt,

  /// The schemas of `propertyNames`, which every key meets: read by the
  /// lowering, which keys the object by the strings they admit.
  final List<Node> names = const [],

  /// The schemas that apply to some of the objects and that no type here
  /// says, an `if` / `then` / `else` or a `dependentSchemas` not read, with
  /// the keys they declare: a class has them as fields of any value.
  final List<ConditionalKeys> conditional = const [],
}) {
  /// Declared properties, in document order.
  final Map<String, PropertyFacet> properties = properties ?? {};

  /// Required keys.
  final Set<String> required = required ?? <String>{};

  /// The keys the schemas of [conditional] declare, in their order.
  Set<String> get conditionalKeys => {
    for (final s in conditional) ...s.keys.keys,
  };

  /// This facet, with the [keys] no object has.
  ObjectFacet forbidding(Set<String> keys) => keyed(forbidden: keys);

  /// This facet, with the keys in [required] every object has and those in
  /// [forbidden] none has.
  ObjectFacet keyed({
    Set<String> required = const {},
    Set<String> forbidden = const {},
  }) => ObjectFacet(
    properties: properties,
    required: {...this.required, ...required},
    additional: additional,
    unevaluated: unevaluated,
    evaluatesRest: evaluatesRest,
    closed: closed,
    allowed: allowed,
    patterns: patterns,
    closedBeyondPatterns: closedBeyondPatterns,
    hasPropertiesKeyword: hasPropertiesKeyword,
    forbidden: {...this.forbidden, ...forbidden},
    minProperties: minProperties,
    minPropertiesAt: minPropertiesAt,
    maxProperties: maxProperties,
    maxPropertiesAt: maxPropertiesAt,
    names: names,
    conditional: conditional,
  );

  /// This facet as one case of its counts says it ([counted]): with the
  /// keys in [required] every object has and those in [absent] none has,
  /// and no counts, which say nothing more of it.
  ObjectFacet cased(Set<String> required, Set<String> absent) => ObjectFacet(
    properties: properties,
    required: {...this.required, ...required},
    additional: additional,
    unevaluated: unevaluated,
    evaluatesRest: evaluatesRest,
    closed: closed,
    allowed: allowed,
    patterns: patterns,
    closedBeyondPatterns: closedBeyondPatterns,
    hasPropertiesKeyword: hasPropertiesKeyword,
    forbidden: {...forbidden, ...absent},
    names: names,
    conditional: conditional,
  );

  /// This facet with its [unevaluated] ignored ([evaluatesRest]).
  ObjectFacet ignoringUnevaluated() =>
      _with(unevaluated: null, evaluatesRest: true, conditional: conditional);

  /// This facet with [schemas] as its [conditional].
  ObjectFacet withConditional(List<ConditionalKeys> schemas) => _with(
    unevaluated: unevaluated,
    evaluatesRest: evaluatesRest,
    conditional: schemas,
  );

  ObjectFacet _with({
    required List<Node>? unevaluated,
    required bool evaluatesRest,
    required List<ConditionalKeys> conditional,
  }) => ObjectFacet(
    properties: properties,
    required: required,
    additional: additional,
    unevaluated: unevaluated,
    evaluatesRest: evaluatesRest,
    closed: closed,
    allowed: allowed,
    patterns: patterns,
    closedBeyondPatterns: closedBeyondPatterns,
    hasPropertiesKeyword: hasPropertiesKeyword,
    forbidden: forbidden,
    minProperties: minProperties,
    minPropertiesAt: minPropertiesAt,
    maxProperties: maxProperties,
    maxPropertiesAt: maxPropertiesAt,
    names: names,
    conditional: conditional,
  );

  /// Whether it evaluates every key, so that an `unevaluatedProperties` met
  /// with it types none: `additionalProperties` (or an
  /// `unevaluatedProperties` of its own) types those no property and no
  /// pattern names, or there are none.
  bool get evaluatesAll => additional != null || closed || closedBeyondPatterns;

  /// Whether [schemas], an [unevaluated] met with it, type no key: it
  /// evaluates every key. Where its own is ignored ([evaluatesRest]), one
  /// that asks nothing still keeps the keys in a map.
  bool leavesNone(List<Node> schemas) =>
      evaluatesAll || evaluatesRest && schemas.any((s) => asksOfRest(s.value));

  /// Whether it says of the keys no property names which there are or what
  /// their values are: a class of it has them all, or there are none. One of
  /// any other facet with a key drops them.
  bool get saysOthers => evaluatesAll || patterns.isNotEmpty;

  /// This facet as the schemas it is met with see it once its own parts
  /// are met: [schemas], its [unevaluated], type the keys no property and
  /// no pattern names, as [additional] does, a `false` among them closing
  /// it to them. A property that only a `not` or an `if` says something of
  /// is none of those evaluated.
  ObjectFacet evaluatedBy(List<Node> schemas) {
    final none = schemas.any((s) => s.value == false);
    bool evaluated(PropertyFacet facet) =>
        facet.plain || facet.parts != null || facet.schemas.isNotEmpty;
    final properties = {
      for (final MapEntry(:key, :value) in this.properties.entries)
        if (evaluated(value))
          key: value
        else if (!none)
          key: PropertyFacet(schemas, within: value.within),
    };
    return ObjectFacet(
      properties: properties,
      required: required,
      additional: none ? null : schemas,
      closed: none && patterns.isEmpty,
      allowed: none && patterns.isEmpty ? properties.keys.toSet() : null,
      patterns: patterns,
      closedBeyondPatterns: none && patterns.isNotEmpty,
      hasPropertiesKeyword: hasPropertiesKeyword,
      forbidden: forbidden,
      minProperties: minProperties,
      minPropertiesAt: minPropertiesAt,
      maxProperties: maxProperties,
      maxPropertiesAt: maxPropertiesAt,
      names: names,
      conditional: conditional,
    );
  }

  /// Whether no object whose keys are among [keys], those of them in
  /// [required] always there, has as many keys as [minProperties] and
  /// [maxProperties] ask: more are required than the most, the fewest are
  /// more than the most, or (closed) more than it can have.
  bool countsAdmitNone(Iterable<String> keys, Set<String> required) {
    final max = maxProperties;
    final min = minProperties ?? 0;
    if (max != null && (required.length > max || min > max)) return true;
    return closed && min > {...keys, ...required}.length;
  }

  /// What [minProperties] and [maxProperties] say of the objects whose keys
  /// are among [keys], those of them in [required] always there ([Counted]):
  /// `null` where no object has as many keys as they ask
  /// ([countsAdmitNone]). The cases, in the order of the keys: for each set
  /// of as many of the others as `maxProperties` leaves room for (all of
  /// them where it leaves room for all), each set of as many of those as
  /// `minProperties` asks for beside the required ones, which a case
  /// requires, leaving out the others the set does not have. An open
  /// object's other keys count too: it has no fewest of these, and where
  /// the required ones are as many as `maxProperties`, no other key
  /// ([Counted.closes]). A keyword that would make more than 1000 cases is
  /// not read ([Counted.unread]), `maxProperties` first.
  Counted? counted(Iterable<String> keys, Set<String> required) {
    if (countsAdmitNone(keys, required)) return null;
    final optional = [
      for (final k in keys)
        if (!required.contains(k)) k,
    ];
    final max = maxProperties;
    final unread = <(String, Node)>[];
    // As many of the others as there is room for.
    var room = optional.length;
    if (max != null && max - required.length < room) {
      if (_sets(room, max - required.length) <= _mostCases) {
        room = max - required.length;
      } else {
        unread.add(('maxProperties', maxPropertiesAt!));
      }
    }
    final sets = room == optional.length
        ? [optional]
        : _subsets(optional, room);
    // As many of those as are asked for.
    final min = closed ? minProperties ?? 0 : 0;
    var asked = 0;
    if (min > required.length) {
      if (sets.length * _sets(room, min - required.length) <= _mostCases) {
        asked = min - required.length;
      } else {
        unread.add(('minProperties', minPropertiesAt!));
      }
    }
    final others = {...optional};
    return Counted(
      [
        for (final set in sets)
          for (final present in _subsets(set, asked))
            (required: {...present}, absent: others.difference({...set})),
      ],
      closes: !closed && max == required.length,
      unread: unread,
    );
  }

  /// The most cases [counted] makes.
  static const _mostCases = 1000;

  /// How many sets of [k] of [n] things there are, or some number past
  /// [_mostCases] where there are more.
  static int _sets(int n, int k) {
    var c = 1;
    for (var i = 1; i <= k && c <= _mostCases; i++) {
      c = c * (n - k + i) ~/ i;
    }
    return c;
  }

  /// The sets of [size] of [items], in order: those of each item first with
  /// as many of those after it as there are room for.
  static List<List<String>> _subsets(List<String> items, int size) => [
    if (size == 0)
      const []
    else
      for (var i = 0; i <= items.length - size; i++)
        for (final rest in _subsets(items.sublist(i + 1), size - 1))
          [items[i], ...rest],
  ];

  /// This facet closed to the keys in [allowed]; its [conditional] still say
  /// what the values of those hold.
  ObjectFacet closedTo(Set<String> allowed) => ObjectFacet(
    properties: properties,
    required: required,
    additional: additional,
    unevaluated: unevaluated,
    evaluatesRest: evaluatesRest,
    closed: true,
    allowed: allowed,
    patterns: patterns,
    closedBeyondPatterns: closedBeyondPatterns,
    hasPropertiesKeyword: hasPropertiesKeyword,
    forbidden: forbidden,
    minProperties: minProperties,
    minPropertiesAt: minPropertiesAt,
    maxProperties: maxProperties,
    maxPropertiesAt: maxPropertiesAt,
    names: names,
    conditional: conditional,
  );

  /// Whether the schema says anything of objects beyond their kind, but for
  /// the keys of [conditional]: a map holds those.
  bool get isEmpty =>
      properties.isEmpty &&
      required.isEmpty &&
      additional == null &&
      unevaluated == null &&
      !evaluatesRest &&
      !closed &&
      patterns.isEmpty &&
      forbidden.isEmpty &&
      minProperties == null &&
      maxProperties == null &&
      names.isEmpty;
}

/// What `minProperties` and `maxProperties` say of which keys an object has
/// ([ObjectFacet.counted]).
final class const Counted(
  /// The cases of which keys are there, in order, at least one: the keys
  /// each requires and those it leaves out.
  final List<({Set<String> required, Set<String> absent})> cases, {

  /// Whether an open object has no key but those it requires: they are as
  /// many as `maxProperties`.
  required final bool closes,

  /// The keywords not read, each with where it is: they would make more
  /// than 1000 cases.
  required final List<(String, Node)> unread,
}) {
  /// Whether [other] says the same: the same cases, in the same order.
  bool same(Counted other) =>
      closes == other.closes &&
      cases.length == other.cases.length &&
      cases.indexed.every(
        (c) =>
            sameKeys(c.$2.required, other.cases[c.$1].required) &&
            sameKeys(c.$2.absent, other.cases[c.$1].absent),
      );
}

/// Whether [x] and [y] are the same keys: both `null`, or as many, each of
/// [x] among [y].
bool sameKeys(Set<String>? x, Set<String>? y) {
  if (x == null || y == null) return x == null && y == null;
  return x.length == y.length && x.containsAll(y);
}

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
    if (!patterns.any(
      (e) => e.$1 == pattern && e.$2.scopedKey == s.scopedKey,
    )) {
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
      unevaluated: closed || b.leavesNone(a.unevaluated ?? const [])
          ? null
          : a.unevaluated,
      evaluatesRest: a.evaluatesRest || b.evaluatesRest,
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
      conditional: joinConditional(a.conditional, b.conditional),
    ),
  );
}

/// The schemas of [a] and [b] ([ObjectFacet.conditional]), each once.
List<ConditionalKeys> joinConditional(
  List<ConditionalKeys> a,
  List<ConditionalKeys> b,
) => [
  ...a,
  for (final s in b)
    if (!a.any((t) => t.at.scopedKey == s.at.scopedKey)) s,
];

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

/// Whether [a] and [b] say the same of objects but for the value of
/// [key] and whether it is required: the same keys, closed or open alike,
/// and the same schemas of the other properties, with nothing else said
/// of them ([PropertyFacet.plain]).
bool alikeBut(ObjectFacet a, ObjectFacet b, String key) {
  if (a.closed != b.closed ||
      a.evaluatesRest != b.evaluatesRest ||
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
    if (p != q || s.scopedKey != t.scopedKey) return false;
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
