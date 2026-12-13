/// What a schema says of objects: its properties, the other keys, the keys
/// it requires or forbids, and what its counts say of which keys are there.
library;

import '../../loader/document.dart';
import '../value_sets.dart';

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
          if (!schemas.any((t) => t.key == s.key)) s,
      ],
      within: [...within, ...other.within],
    );
  }

  /// This facet with its value among those of [set] too, as [at] says.
  PropertyFacet restricted(ValueSet set, Node at) =>
      PropertyFacet(schemas, within: [...within, (set, at)], parts: parts);
}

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
}) {
  /// Declared properties, in document order.
  final Map<String, PropertyFacet> properties = properties ?? {};

  /// Required keys.
  final Set<String> required = required ?? <String>{};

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
  );

  /// This facet as one case of its counts says it ([counted]): with the
  /// keys in [required] every object has and those in [absent] none has,
  /// and no counts, which say nothing more of it.
  ObjectFacet cased(Set<String> required, Set<String> absent) => ObjectFacet(
    properties: properties,
    required: {...this.required, ...required},
    additional: additional,
    unevaluated: unevaluated,
    closed: closed,
    allowed: allowed,
    patterns: patterns,
    closedBeyondPatterns: closedBeyondPatterns,
    hasPropertiesKeyword: hasPropertiesKeyword,
    forbidden: {...forbidden, ...absent},
    names: names,
  );

  /// This facet with [schemas] as its [unevaluated].
  ObjectFacet withUnevaluated(List<Node>? schemas) => ObjectFacet(
    properties: properties,
    required: required,
    additional: additional,
    unevaluated: schemas,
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
  );

  /// Whether it evaluates every key, so that an `unevaluatedProperties` met
  /// with it types none: `additionalProperties` (or an
  /// `unevaluatedProperties` of its own) types those no property and no
  /// pattern names, or there are none.
  bool get evaluatesAll => additional != null || closed || closedBeyondPatterns;

  /// This facet as the schemas it is met with see it once its own parts
  /// are met: [schemas], its [unevaluated], type the keys no property and
  /// no pattern names, as [additional] does, a `false` among them closing
  /// it to them.
  ObjectFacet evaluatedBy(List<Node> schemas) {
    final none = schemas.any((s) => s.value == false);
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

  /// This facet closed to the keys in [allowed].
  ObjectFacet closedTo(Set<String> allowed) => ObjectFacet(
    properties: properties,
    required: required,
    additional: additional,
    unevaluated: unevaluated,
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
  );

  /// Whether the schema says anything of objects beyond their kind.
  bool get isEmpty =>
      properties.isEmpty &&
      required.isEmpty &&
      additional == null &&
      unevaluated == null &&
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
            _sameKeys(c.$2.required, other.cases[c.$1].required) &&
            _sameKeys(c.$2.absent, other.cases[c.$1].absent),
      );

  static bool _sameKeys(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);
}
