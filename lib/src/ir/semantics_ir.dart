/// Stage 1: what a schema admits, as far as Dart types can say it.
///
/// An [Info] is the normalized reading of one schema: the kinds of JSON value
/// it admits, the values it lists, its object and array facets, its union of
/// variants, and whether it is only a reference to a named schema. Infos do
/// not depend on the read/write view: properties keep their `readOnly` /
/// `writeOnly` flags, which lowering applies.
library;

import 'dart:convert';

import '../loader/document.dart';
import '../loader/exact_number.dart';
import 'value_sets.dart';

/// Kinds of JSON value, as bits. `integer` is a part of `number`.
abstract final class Kind {
  /// `null`.
  static const nul = 1;

  /// `true`, `false`.
  static const boolean = 2;

  /// Numbers with no fraction.
  static const integer = 4;

  /// Numbers with a fraction (with [integer], every number).
  static const fraction = 8;

  /// Every number.
  static const number = integer | fraction;

  /// Strings.
  static const string = 16;

  /// Arrays.
  static const array = 32;

  /// Objects.
  static const object = 64;

  /// Every kind.
  static const all = 127;

  /// The kind of a JSON value (integral doubles are integers).
  static int of(Object? value) => switch (value) {
    null => nul,
    bool() => boolean,
    int() => integer,
    double() => value == value.truncateToDouble() ? integer : fraction,
    ExactNumber() => value.isInteger ? integer : fraction,
    String() => string,
    List<Object?>() => array,
    // The other JSON values are objects.
    _ => object,
  };

  /// The kinds named by a JSON Schema `type` name; `null` for a name JSON
  /// Schema does not have (which says nothing).
  static int? named(String name) => switch (name) {
    'null' => nul,
    'boolean' => boolean,
    'integer' => integer,
    'number' => number,
    'string' => string,
    'array' => array,
    'object' => object,
    _ => null,
  };
}

/// Annotations of a schema, and the value constraints it states, which no
/// Dart type says.
final class Doc {
  /// Creates annotations.
  const Doc({
    this.title,
    this.description,
    this.deprecated = false,
    this.hasDefault = false,
    this.defaultValue,
    this.constraints = const {},
  });

  /// No annotations.
  static const none = Doc();

  /// `title`.
  final String? title;

  /// `description`.
  final String? description;

  /// `deprecated: true`.
  final bool deprecated;

  /// Whether `default` is present.
  final bool hasDefault;

  /// `default`.
  final Object? defaultValue;

  /// The value constraints (bounds, `multipleOf`, lengths, `pattern`,
  /// counts, `uniqueItems: true`), by the keyword 2020-12 names each: of
  /// every kind of value, which [Info.noted] leaves to the kinds a schema
  /// admits. `pattern` and `multipleOf` are lists, as a value meets each
  /// that the schemas it meets state.
  final Map<String, Object?> constraints;

  /// The kind of value the constraint [keyword] ([constraints]) is of.
  static int kindOf(String keyword) => switch (keyword) {
    'minLength' || 'maxLength' || 'pattern' => Kind.string,
    'minItems' || 'maxItems' || 'uniqueItems' => Kind.array,
    'minProperties' || 'maxProperties' => Kind.object,
    _ => Kind.number,
  };

  /// These annotations, where [other], of the same value, fills what they
  /// lack, with the constraints of both: of a keyword both state, the one
  /// that admits fewest values, and each `pattern` and `multipleOf`.
  Doc orElse(Doc other) => Doc(
    title: title ?? other.title,
    description: description ?? other.description,
    deprecated: deprecated || other.deprecated,
    hasDefault: hasDefault || other.hasDefault,
    defaultValue: hasDefault ? defaultValue : other.defaultValue,
    constraints: other.constraints.isEmpty
        ? constraints
        : constraints.isEmpty
        ? other.constraints
        : {
            ...other.constraints,
            for (final MapEntry(:key, :value) in constraints.entries)
              key: _tighter(key, value, other.constraints[key]),
          },
  );

  /// Of [a] and [b], the values of the constraint [keyword] two schemas of
  /// the same value state ([b] `null` where one does not), what the value
  /// meets.
  static Object? _tighter(String keyword, Object? a, Object? b) =>
      switch (keyword) {
        _ when b == null => a,
        'pattern' || 'multipleOf' => [
          ...a as List<Object?>,
          for (final v in b as List<Object?>)
            if (!a.contains(v)) v,
        ],
        'minimum' ||
        'exclusiveMinimum' ||
        'minLength' ||
        'minItems' ||
        'minProperties' => (a as num) < (b as num) ? b : a,
        'uniqueItems' => a,
        _ => (a as num) > (b as num) ? b : a,
      };

  /// These annotations with [constraints] for theirs.
  Doc withConstraints(Map<String, Object?> constraints) => Doc(
    title: title,
    description: description,
    deprecated: deprecated,
    hasDefault: hasDefault,
    defaultValue: defaultValue,
    constraints: constraints,
  );
}

/// The schemas of one property, met.
final class PropertyFacet {
  /// Creates a property facet.
  PropertyFacet(this.schemas, {this.within = const [], this.parts});

  /// Every schema that applies to the property's value; of a facet of
  /// [parts], those of the first.
  final List<Node> schemas;

  /// The values the property's value is among beside what [schemas] (or
  /// [parts]) say, each with where that is said: what a `not` or an `if`
  /// leaves of it (`Analyzer.restrict`).
  final List<(ValueSet, Node)> within;

  /// Where the value is that of one of several parts, those parts, in
  /// their order (the parts of an `if` / `then` / `else` that differ in
  /// this property alone); `null` for a facet of [schemas] alone.
  final List<PropertyFacet>? parts;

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
final class ObjectFacet {
  /// Creates an object facet.
  ObjectFacet({
    Map<String, PropertyFacet>? properties,
    Set<String>? required,
    this.additional,
    this.unevaluated,
    this.closed = false,
    this.allowed,
    this.patterns = const [],
    this.closedBeyondPatterns = false,
    this.hasPropertiesKeyword = false,
    this.forbidden = const {},
    this.minProperties,
    this.minPropertiesAt,
    this.maxProperties,
    this.maxPropertiesAt,
    this.names = const [],
  }) : properties = properties ?? {},
       required = required ?? <String>{};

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

  /// The schemas of `propertyNames`, which every key meets: read by the
  /// lowering, which keys the object by the strings they admit.
  final List<Node> names;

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

  /// Declared properties, in document order.
  final Map<String, PropertyFacet> properties;

  /// Required keys.
  final Set<String> required;

  /// Schemas every other key's value meets (`additionalProperties`), or
  /// `null` when other keys may have any value.
  final List<Node>? additional;

  /// While the parts of the schema that says it are met: the schemas of
  /// its `unevaluatedProperties`, which the values of the keys none of its
  /// parts evaluates meet (none where it admits every value). Then they are
  /// [additional] ([evaluated]): to the schemas it is met with, it evaluates
  /// every key.
  final List<Node>? unevaluated;

  /// Whether keys other than [allowed] are forbidden.
  final bool closed;

  /// When [closed]: the keys allowed.
  final Set<String>? allowed;

  /// `patternProperties`: patterns and their schemas.
  final List<(String, Node)> patterns;

  /// Whether keys that no property and no pattern names are forbidden
  /// (`additionalProperties: false` beside `patternProperties`): the other
  /// keys' values are those the patterns give.
  final bool closedBeyondPatterns;

  /// Whether `properties` was written (even empty).
  final bool hasPropertiesKeyword;

  /// Keys no object has: those other members of a `oneOf` require (see
  /// `Lowering`).
  final Set<String> forbidden;

  /// `minProperties`: the fewest keys an object has.
  final int? minProperties;

  /// Where [minProperties] is said: the keyword, set with it.
  final Node? minPropertiesAt;

  /// `maxProperties`: the most keys an object has.
  final int? maxProperties;

  /// Where [maxProperties] is said: the keyword, set with it.
  final Node? maxPropertiesAt;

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
final class Counted {
  /// Creates what they say.
  const Counted(this.cases, {required this.closes, required this.unread});

  /// The cases of which keys are there, in order, at least one: the keys
  /// each requires and those it leaves out.
  final List<({Set<String> required, Set<String> absent})> cases;

  /// Whether an open object has no key but those it requires: they are as
  /// many as `maxProperties`.
  final bool closes;

  /// The keywords not read, each with where it is: they would make more
  /// than 1000 cases.
  final List<(String, Node)> unread;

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

/// The items of an array from [from] on, each one of [values]: those
/// `maxContains: 0` leaves, where what its `contains` admits is said.
final class ItemsWithin {
  /// Creates the bound.
  const ItemsWithin(this.from, this.values, this.at);

  /// The first item it bounds.
  final int from;

  /// The values each item is.
  final ValueSet values;

  /// Where the `contains` is, for a warning where no Dart type says them.
  final String at;
}

/// The items of an array from [from] on, each matching one of
/// [alternatives] at least (each the schemas one item meets): those an
/// `unevaluatedItems` is left to, which a `contains` beside it evaluates
/// where they match it, and which match the `unevaluatedItems` otherwise.
final class ItemsAnyOf {
  /// Creates the bound.
  const ItemsAnyOf(this.from, this.alternatives);

  /// The first item it bounds.
  final int from;

  /// What each item matches one of.
  final List<List<Node>> alternatives;
}

/// What a schema says of arrays.
final class ArrayFacet {
  /// Creates an array facet.
  ArrayFacet({
    this.items = const [],
    this.prefix = const [],
    this.closed = false,
    this.evaluatesRest = false,
    this.unevaluated,
    this.holders = const [],
    this.branchHolders = const [],
    this.unsaid = const [],
    this.said = const {},
    this.anyOf = const [],
    this.minItems,
    this.maxItems,
    this.contains = const [],
    this.within = const [],
    this.matchless = false,
  });

  /// Whether a keyword that admits every item evaluates those past
  /// [prefix] (`items: true`, an `unevaluatedItems` read as `true`).
  final bool evaluatesRest;

  /// While the parts of the schema that says it are met: the schemas of
  /// its `unevaluatedItems`, which the items none of its parts evaluates
  /// meet (none where it admits every value). Then they type those items
  /// (`Analyzer._evaluated`): to the schemas it is met with, it evaluates
  /// every item.
  final List<Node>? unevaluated;

  /// The schemas of its parts whose `contains` evaluates the items it
  /// matches (one whose `maxContains` is not 0), for the `unevaluatedItems`
  /// of a schema they are parts of: what it is left to need not match it.
  final List<Node> holders;

  /// The [holders] of the other members of an `anyOf` it is a member of:
  /// they evaluate the items they match where those members match too,
  /// which need not be where it does.
  final List<Node> branchHolders;

  /// The `contains` and `maxContains` of its parts no Dart type says, but
  /// an `unevaluatedItems` around them can ([said]): the lowering warns of
  /// those left.
  final List<Node> unsaid;

  /// Of the schema whose [unevaluated] it has: the `contains` and
  /// `maxContains` of its parts that no array its Dart type admits and it
  /// rejects is owed to, by key (design.md: contains / maxContains
  /// は意味で帰属させる).
  final Set<String> said;

  /// What the items past those an `unevaluatedItems` is left to match one
  /// of: a `contains` beside it, or it.
  final List<ItemsAnyOf> anyOf;

  /// Whether it evaluates every item, so that an `unevaluatedItems` met
  /// with it types none: `items` types those past [prefix], or there are
  /// none.
  bool get evaluatesAll => items.isNotEmpty || closed || evaluatesRest;

  /// This facet with the [holders], [branchHolders], [unsaid] and [said] of
  /// [other] too, which it is met with but adds nothing to.
  ArrayFacet withHoldersOf(ArrayFacet other) => ArrayFacet(
    items: items,
    prefix: prefix,
    closed: closed,
    evaluatesRest: evaluatesRest,
    unevaluated: unevaluated,
    holders: joinNodes(holders, other.holders),
    branchHolders: joinNodes(branchHolders, other.branchHolders),
    unsaid: joinNodes(unsaid, other.unsaid),
    said: other.said.isEmpty ? said : {...said, ...other.said},
    anyOf: anyOf,
    minItems: minItems,
    maxItems: maxItems,
    contains: contains,
    within: within,
    matchless: matchless,
  );

  /// This facet with [others] among its [branchHolders].
  ArrayFacet withBranchHolders(List<Node> others) => ArrayFacet(
    items: items,
    prefix: prefix,
    closed: closed,
    evaluatesRest: evaluatesRest,
    unevaluated: unevaluated,
    holders: holders,
    branchHolders: joinNodes(branchHolders, others),
    unsaid: unsaid,
    said: said,
    anyOf: anyOf,
    minItems: minItems,
    maxItems: maxItems,
    contains: contains,
    within: within,
    matchless: matchless,
  );

  /// Whether it has something for the `unevaluatedItems` of a schema it is
  /// a part of, or for the lowering to warn of or not: [holders],
  /// [branchHolders], [unsaid] or [said].
  bool get holds =>
      holders.isNotEmpty ||
      branchHolders.isNotEmpty ||
      unsaid.isNotEmpty ||
      said.isNotEmpty;

  /// [a] and the nodes of [b] it does not have, by key.
  static List<Node> joinNodes(List<Node> a, List<Node> b) {
    if (b.isEmpty) return a;
    if (a.isEmpty) return b;
    final keys = {for (final n in a) n.key};
    final added = [
      for (final n in b)
        if (keys.add(n.key)) n,
    ];
    return added.isEmpty ? a : [...a, ...added];
  }

  /// The schemas of `contains` of which an item at least matches each, read
  /// by the lowering: of a closed tuple, where one item is at one place
  /// (kanagata's `matchedOne`).
  final List<Node> contains;

  /// What `maxContains: 0` leaves of the items.
  final List<ItemsWithin> within;

  /// Whether no array has as many items matching its `contains` as it asks
  /// (`minContains` past `maxContains`).
  final bool matchless;

  /// Schemas every item past [prefix] meets.
  final List<Node> items;

  /// Schemas of the first items, by position.
  final List<List<Node>> prefix;

  /// Whether no item past [prefix] is allowed (`items: false`).
  final bool closed;

  /// `minItems`.
  final int? minItems;

  /// `maxItems`.
  final int? maxItems;

  /// Whether no array has a length it admits: `maxItems` below `minItems`,
  /// or `minItems` past the items a closed tuple has; or none matches its
  /// `contains` as it asks.
  bool get admitsNone {
    final min = minItems ?? 0;
    final max = maxItems;
    return matchless ||
        (max != null && max < min) ||
        (closed && min > prefix.length);
  }

  /// Whether [value], one a schema lists, has as many items as it admits
  /// ([minItems] to [maxItems]); a value that is no array has.
  bool counts(Object? value) {
    if (value is! List<Object?>) return true;
    final max = maxItems;
    return !admitsNone &&
        value.length >= (minItems ?? 0) &&
        (max == null || value.length <= max);
  }
}

/// `discriminator`: a hint for decoding a union.
final class Discriminator {
  /// Creates a discriminator.
  const Discriminator(this.propertyName, this.mapping, this.at);

  /// The property whose value names the member.
  final String propertyName;

  /// Explicit `mapping` values and the nodes they name.
  final Map<String, Node> mapping;

  /// Where it is written.
  final String at;
}

/// A union of variants (`oneOf`, `anyOf`), each already met with the
/// keywords beside it.
final class UnionFacet {
  /// Creates a union facet.
  UnionFacet(
    this.variants, {
    required this.exactlyOne,
    this.discriminator,
    this.passes = false,
    this.ofKinds = false,
  });

  /// The variants, in document order.
  final List<Variant> variants;

  /// `oneOf` (exactly one member admits the value) rather than `anyOf`.
  final bool exactlyOne;

  /// The discriminator, if any.
  final Discriminator? discriminator;

  /// Whether the values of the kinds no variant admits pass it: the
  /// keywords of its schema and members make them some kinds only, and none
  /// says its kinds (kanagata's `typelessKinds`). Where a schema met with
  /// it says other kinds, their values pass it (see `Analyzer.meet`).
  final bool passes;

  /// Whether keywords alone say its kinds, its schema's own among them: a
  /// union of kinds, one of them admitting a value, where its variants left
  /// are of kinds apart (see `Lowering`).
  final bool ofKinds;
}

/// One variant of a union: its schema read with the keywords beside the
/// union.
final class Variant {
  /// Creates a variant.
  Variant(this.member, this.info, {this.keys});

  /// The member as written.
  final Node member;

  /// What the variant admits.
  final Info info;

  /// Of a `oneOf` member that asks nothing but some keys
  /// (`{required: [a]}`), or nothing but some keys of the values of a
  /// reference (`{$ref: Lookup, required: [id]}`): those keys. Other
  /// members of the `oneOf` that ask them of the same values lack them (see
  /// `Lowering`).
  final MemberKeys? keys;
}

/// The keys a `oneOf` member asks for, all it asks ([Variant.keys]).
final class MemberKeys {
  /// Creates the keys.
  const MemberKeys(this.names, {this.beside});

  /// The keys.
  final List<String> names;

  /// Where the member asks them of the values of a `$ref` or `$dynamicRef`
  /// beside them and nothing else: the key of the schema it reaches. `null`
  /// where it asks them of every value.
  final String? beside;
}

/// The normalized reading of a schema.
final class Info {
  /// Creates an info.
  Info({
    required this.node,
    this.kinds = Kind.all,
    this.said = false,
    this.typed = Kind.all,
    this.implied = 0,
    this.keyed = 0,
    this.literals,
    this.object,
    this.array,
    this.doubleFormat = false,
    this.binary = false,
    this.union,
    this.alias,
    this.refs = const [],
    this.doc = Doc.none,
    this.readOnly = false,
    this.writeOnly = false,
    this.constraint = false,
    this.meets,
    this.admits,
  });

  /// The schema it reads (the first one, for a met schema).
  final Node node;

  /// Whether its keywords for values of one kind (bounds, lengths,
  /// `pattern`, `multipleOf`), its own and those of the schemas met with it,
  /// admit a value; `null` where it has none. A value of another kind
  /// passes.
  final bool Function(Object?)? admits;

  /// What it meets, where it is the schemas of one property or item met
  /// into one (`Analyzer.meetNodes`): a key the same for every meet of
  /// them, by which the lowering knows one reached again inside itself.
  final String? meets;

  /// The kinds of value `type`, `const` or `enum` say it admits ([Kind]
  /// bits; 0 admits none); when none of them is there, those a schema met
  /// with it that says its kinds passes: every kind, but those a `not`
  /// leaves out.
  final int kinds;

  /// Whether `type`, `const` or `enum` (in it or a schema met with it) said
  /// [kinds].
  final bool said;

  /// The kinds `type` says, in it and the schemas met with it (every kind
  /// where none says them): those before the values it lists narrow
  /// [kinds], which name a variant of it (`Lowering`).
  final int typed;

  /// The kinds its object and array keywords make the value where nothing
  /// says its kinds: `{ required: [a] }` is an object.
  final int implied;

  /// The kinds of all its keywords for values of one kind, `contains`,
  /// `propertyNames`, `dependentRequired` and `dependentSchemas` among
  /// them, and string and number keywords: where they are several, objects
  /// or arrays among them, and nothing says its kinds, the value is of
  /// those (kanagata's `keywordsOf`): `{ required: [a], maxLength: 0 }` is
  /// an object or a string.
  final int keyed;

  /// The kinds of value a schema admits that `type`, `const` and `enum` do
  /// not say the kinds of: those of its keywords ([keyed]) where they are
  /// several, else those its object and array keywords make it
  /// ([implied]), else every kind; of [kinds], those a schema met with it
  /// that says others passes (all but those a `not` leaves out).
  static int unsaid(int kinds, int implied, int keyed) {
    if (several(keyed)) return keyed & kinds;
    return implied == 0 ? kinds : implied & kinds;
  }

  /// Whether [keyed] names several kinds, objects or arrays among them: the
  /// numbers count as one.
  static bool several(int keyed) {
    if (keyed & (Kind.object | Kind.array) == 0) return false;
    var count = 0;
    for (final k in const [
      Kind.object,
      Kind.array,
      Kind.string,
      Kind.number,
      Kind.boolean,
      Kind.nul,
    ]) {
      if (keyed & k != 0) count++;
    }
    return count > 1;
  }

  /// The kinds of value it admits: no arrays where none has a length it
  /// admits.
  int get effectiveKinds {
    final k = said ? kinds : unsaid(kinds, implied, keyed);
    return array?.admitsNone ?? false ? k & ~Kind.array : k;
  }

  /// The values it admits, when it lists them (`enum`, `const`).
  final List<Object?>? literals;

  /// What it says of objects.
  final ObjectFacet? object;

  /// What it says of arrays.
  final ArrayFacet? array;

  /// `format: float` / `double`.
  final bool doubleFormat;

  /// `format: binary` (or binary `contentMediaType` without encoding).
  final bool binary;

  /// Its variants, when it is a union.
  final UnionFacet? union;

  /// The named schema it is only a reference to, if any.
  final Node? alias;

  /// The schemas it meets by reference (`$ref`, `$dynamicRef`) that the
  /// others add something to (it is the one they add nothing to: [alias]),
  /// in order: where that is nothing of its Dart type, it is the first of
  /// them there (`Lowering`).
  final List<Node> refs;

  /// Its annotations.
  final Doc doc;

  /// Its annotations, with the constraints of the kinds of value it admits
  /// alone: none where it lists its values ([listsValues]), which meet them.
  Doc get noted {
    final constraints = doc.constraints;
    if (constraints.isEmpty) return doc;
    final kinds = listsValues ? 0 : effectiveKinds;
    final kept = {
      for (final MapEntry(:key, :value) in constraints.entries)
        if (Doc.kindOf(key) & kinds != 0) key: value,
    };
    return kept.length == constraints.length ? doc : doc.withConstraints(kept);
  }

  /// Whether it lists its values: by `enum` or `const`, or in every member
  /// of its union that admits a value but `null`.
  bool get listsValues =>
      literals != null ||
      (union?.variants.every(
            (v) => v.info.effectiveKinds & ~Kind.nul == 0 || v.info.listsValues,
          ) ??
          false);

  /// `readOnly: true` (on it or a schema it refers to).
  final bool readOnly;

  /// `writeOnly: true` (on it or a schema it refers to).
  final bool writeOnly;

  /// Whether it says anything beyond annotations (used to tell a bare
  /// reference from one with keywords beside it).
  final bool constraint;

  /// Whether it admits no value.
  bool get isNever =>
      effectiveKinds == 0 || (literals != null && literals!.isEmpty);

  /// Whether it admits `null`.
  bool get admitsNull =>
      effectiveKinds & Kind.nul != 0 &&
      (literals == null || literals!.any((v) => v == null));

  /// A copy with other values.
  Info copyWith({
    Node? node,
    int? kinds,
    bool? said,
    int? typed,
    int? implied,
    int? keyed,
    List<Object?>? literals,
    bool clearLiterals = false,
    ObjectFacet? object,
    bool clearObject = false,
    ArrayFacet? array,
    bool clearArray = false,
    bool? doubleFormat,
    bool? binary,
    UnionFacet? union,
    bool clearUnion = false,
    Node? alias,
    bool clearAlias = false,
    List<Node>? refs,
    Doc? doc,
    bool? readOnly,
    bool? writeOnly,
    bool? constraint,
    String? meets,
    bool Function(Object?)? admits,
  }) => Info(
    node: node ?? this.node,
    kinds: kinds ?? this.kinds,
    said: said ?? this.said,
    typed: typed ?? this.typed,
    implied: implied ?? this.implied,
    keyed: keyed ?? this.keyed,
    literals: clearLiterals ? null : (literals ?? this.literals),
    object: clearObject ? null : (object ?? this.object),
    array: clearArray ? null : (array ?? this.array),
    doubleFormat: doubleFormat ?? this.doubleFormat,
    binary: binary ?? this.binary,
    union: clearUnion ? null : (union ?? this.union),
    alias: clearAlias ? null : (alias ?? this.alias),
    refs: refs ?? this.refs,
    doc: doc ?? this.doc,
    readOnly: readOnly ?? this.readOnly,
    writeOnly: writeOnly ?? this.writeOnly,
    constraint: constraint ?? this.constraint,
    admits: admits ?? this.admits,
    // Another value of kinds, values or facets is another schema.
    meets:
        meets ??
        (kinds == null &&
                said == null &&
                implied == null &&
                keyed == null &&
                literals == null &&
                !clearLiterals &&
                object == null &&
                !clearObject &&
                array == null &&
                !clearArray &&
                union == null &&
                !clearUnion
            ? this.meets
            : null),
  );
}

/// Whether two JSON values are equal as JSON Schema compares them: numbers
/// by value, objects regardless of key order.
bool jsonEquals(Object? a, Object? b) {
  if (a is num && b is num) return a == b;
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!jsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map<String, Object?> && b is Map<String, Object?>) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!jsonEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is ExactNumber && b is ExactNumber) return a.equals(b);
  if (a is num || b is num) return false;
  return a == b;
}

/// [value], a value a document says, as JSON text: an [ExactNumber] as the
/// document writes it.
String jsonText(Object? value) => switch (value) {
  null => 'null',
  String() => _plainJson(value) ? '"$value"' : jsonEncode(value),
  int() || bool() => '$value',
  double() when value == value.truncateToDouble() && value.abs() < 1e15 =>
    '${value.toInt()}.0',
  double() => '$value',
  ExactNumber(:final text) => text,
  List<Object?>() => '[${value.map(jsonText).join(', ')}]',
  _ =>
    '{${(value as Map<String, Object?>).entries.map((e) => '${jsonText(e.key)}: ${jsonText(e.value)}').join(', ')}}',
};

/// Whether JSON writes [text] as it is between its quotes: it has no
/// control character, `"`, `\` or surrogate.
bool _plainJson(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c < 0x20 || c == 0x22 || c == 0x5c || (c >= 0xd800 && c <= 0xdfff)) {
      return false;
    }
  }
  return true;
}

/// Whether [value] is a number no Dart number holds as it is (an
/// [ExactNumber]), or an array or object with one in it.
bool inexact(Object? value) => switch (value) {
  ExactNumber() => true,
  List<Object?>() => value.any(inexact),
  Map<String, Object?>() => value.values.any(inexact),
  _ => false,
};
