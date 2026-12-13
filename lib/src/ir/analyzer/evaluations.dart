/// `unevaluatedProperties` and `unevaluatedItems`: what evaluates the keys
/// and items left to them, and where which are left depends on what no Dart
/// type says. Read from the document alone.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../refutation.dart';
import '../semantics_ir.dart';
import '../values.dart';
import 'conditionals.dart';
import 'keywords.dart';
import 'references.dart';

/// Reads what evaluates the keys and items of a value.
final class Evaluations(
  /// The document.
  final Document document,

  /// What schemas do not admit, whose targets are what references reach.
  final Refuter refuter,

  /// How schemas read their `if` / `then` / `else`.
  final Conditionals conditionals,

  /// Where references reach.
  final References references,
) {
  OasVersion get _version => document.version;

  /// `unevaluatedProperties` / `unevaluatedItems` ([key]) of the schema [m]
  /// where nothing next to it evaluates: then it is `additionalProperties`
  /// / `items`. `null` where it is not that, or absent.
  Object? unevaluated(Map<String, Object?> m, String key) {
    if (!_version.isJsonSchema || !m.containsKey(key)) return null;
    final evaluating = key == 'unevaluatedItems'
        ? evaluatingItemKeywords
        : evaluatingKeywords;
    return evaluating.any(m.containsKey) ? null : m[key];
  }

  /// Whether what is left to the `unevaluatedProperties` or
  /// `unevaluatedItems` of the schema [m] at [node] depends on an `if` /
  /// `then` / `else` that asks something, in it or in the schemas its
  /// `allOf` lists, alone: read part by part, nothing else leaves it to the
  /// value ([unreadKeys], [unreadItems]).
  bool leftToConditional(Node node, Map<String, Object?> m) {
    if (!_version.isJsonSchema) return false;
    const conditional = 'if / then / else';
    if (!m.containsKey('additionalProperties') &&
        unevaluated(m, 'unevaluatedProperties') == null &&
        m.containsKey('unevaluatedProperties') &&
        asksOfRest(m['unevaluatedProperties']) &&
        unreadKeys(node) == conditional &&
        unreadKeys(node, perPart: true) == null) {
      return true;
    }
    final up = m['unevaluatedItems'];
    return !m.containsKey('items') &&
        evaluatingItemKeywords.any(m.containsKey) &&
        (up == false || (up is Map<String, Object?> && !isEmptySchema(up))) &&
        unreadItems(node) == conditional &&
        unreadItems(node, perPart: true) == null;
  }

  /// Of the `unevaluatedProperties` of the schema at [node]: the keywords
  /// the analysis does not read that evaluate keys not evaluated anyway
  /// ([_unreadKeys]); `null` where none does. Which keys are left to it
  /// depends on the value where one does: no Dart type says that. Read
  /// [perPart], an `if` / `then` / `else` that asks something, in it or in
  /// the schemas its `allOf` lists at any depth, evaluates in each of its
  /// parts, as allOf does.
  String? unreadKeys(Node node, {bool perPart = false}) =>
      _unreadKeys(node, const {}, {}, top: true, perPart: perPart);

  /// Of the `unevaluatedItems` of the schema at [node]: the keywords the
  /// analysis does not read that evaluate items not evaluated anyway
  /// ([_unreadItems]); `null` where none does. Read [perPart], as
  /// [unreadKeys] reads it.
  String? unreadItems(Node node, {bool perPart = false}) =>
      _unreadItems(node, {}, top: true, perPart: perPart);

  /// Of an `unevaluatedProperties` in the schema at [node]: the keywords the
  /// analysis does not read (an `if` / `then` / `else` no Dart type says,
  /// `dependentSchemas`) that evaluate keys not evaluated anyway: by the
  /// schemas on the way to them ([named], [patterns]) and those that apply
  /// wherever they do ([_keysAnyway]); in it or in a schema its `allOf`,
  /// `oneOf`, `anyOf`, references and the part of an `if` / `then` /
  /// `else` every object matches ([Conditionals.parts]) reach (not past one
  /// that evaluates every key); `null` where none does (kanagata's
  /// `ifAdds`). Read [perPart] as [unreadKeys] says.
  String? _unreadKeys(
    Node node,
    Set<String> named,
    Set<String> visiting, {
    required bool top,
    List<String> patterns = const [],
    bool perPart = false,
  }) {
    final here = document.enter(node);
    if (!visiting.add(here.key)) return null;
    final m = here.map;
    if (m == null) return null;
    final anyway = _keysAnyway(here, {}, top: top);
    if (anyway == null) return null;
    final names = {...named, ...anyway.names};
    final matched = [...patterns, ...anyway.patterns];
    bool evaluatesOthers(Node branch) {
      final keys = _evaluatedKeys(branch, {});
      return keys == null ||
          keys.any(
            (k) =>
                !names.contains(k) &&
                !matched.any((p) => patternMatches(p, k) == true),
          );
    }

    // An if / then / else a Dart type says evaluates in the part every
    // object matches, as allOf does.
    final objectParts = conditionals.parts(here, m, Kind.object);
    final apart =
        perPart && conditionals.asks(m) && conditionals.of(here, m) == null;
    if (!apart &&
        m.containsKey('if') &&
        conditionals.of(here, m) == null &&
        [
          'if',
          if (m.containsKey('then')) 'then',
          if (m.containsKey('else')) 'else',
        ].any((k) => evaluatesOthers(here.child(k)))) {
      return 'if / then / else';
    }
    final dependent = m['dependentSchemas'];
    if (dependent is Map<String, Object?> &&
        dependent.keys.any(
          (k) => evaluatesOthers(here.child('dependentSchemas').child(k)),
        )) {
      return 'dependentSchemas';
    }
    final reached = <(Node, bool)>[
      if (m[r'$ref'] case final String ref)
        (document.resolve(here, ref), false),
      if (m[r'$dynamicRef'] case final String ref)
        (references.dynamicReach(here, ref).node, false),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (m[key] case final List<Object?> members)
          for (var i = 0; i < members.length; i++)
            (here.child(key).child('$i'), perPart && key == 'allOf'),
      for (final part in objectParts) (part, false),
      if (apart)
        for (final key in const ['if', 'then', 'else'])
          if (m.containsKey(key)) (here.child(key), false),
    ];
    for (final (r, inParts) in reached) {
      final unread = _unreadKeys(
        r,
        names,
        visiting,
        top: false,
        patterns: matched,
        perPart: inParts,
      );
      if (unread != null) return unread;
    }
    return null;
  }

  /// The keys the schema at [node] evaluates wherever it matches: those its
  /// `properties` name and its `patternProperties` match, and so of the
  /// schemas its references, `allOf` and the part of an `if` / `then` /
  /// `else` every object matches reach; `null` where it evaluates every key
  /// (`additionalProperties`, and an `unevaluatedProperties` but the one
  /// they are read for, at [top]).
  ({Set<String> names, List<String> patterns})? _keysAnyway(
    Node node,
    Set<String> visiting, {
    required bool top,
  }) {
    final here = document.enter(node);
    final names = <String>{};
    final patterns = <String>[];
    if (!visiting.add(here.key)) return (names: names, patterns: patterns);
    final m = here.map;
    if (m == null) return (names: names, patterns: patterns);
    if (m.containsKey('additionalProperties') ||
        (!top && m.containsKey('unevaluatedProperties'))) {
      return null;
    }
    if (m['properties'] case final Map<String, Object?> props) {
      names.addAll(props.keys);
    }
    if (m['patternProperties'] case final Map<String, Object?> pp) {
      patterns.addAll(pp.keys);
    }
    final held = <Node>[
      for (final target in refuter.targets(here)) target.node,
      if (m['allOf'] case final List<Object?> members)
        for (var i = 0; i < members.length; i++)
          here.child('allOf').child('$i'),
      ...conditionals.parts(here, m, Kind.object),
    ];
    for (final h in held) {
      final more = _keysAnyway(h, visiting, top: false);
      if (more == null) return null;
      names.addAll(more.names);
      patterns.addAll(more.patterns);
    }
    return (names: names, patterns: patterns);
  }

  /// The keys the schema at [node] may evaluate: those its `properties`
  /// name, and those of the schemas its applicators hold for the value
  /// itself; `null` where it may evaluate others (`additionalProperties`,
  /// `patternProperties`, `unevaluatedProperties`, a `$dynamicRef`).
  Set<String>? _evaluatedKeys(Node node, Set<String> visiting) {
    final here = document.enter(node);
    if (!visiting.add(here.key)) return const {};
    final m = here.map;
    if (m == null) return const {};
    if (m.containsKey('additionalProperties') ||
        m.containsKey('patternProperties') ||
        m.containsKey('unevaluatedProperties') ||
        m.containsKey(r'$dynamicRef')) {
      return null;
    }
    final keys = <String>{};
    if (m['properties'] case final Map<String, Object?> props) {
      keys.addAll(props.keys);
    }
    final held = <Node>[
      if (m[r'$ref'] case final String ref) document.resolve(here, ref),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (m[key] case final List<Object?> members)
          for (var i = 0; i < members.length; i++) here.child(key).child('$i'),
      if (m.containsKey('if'))
        for (final key in const ['if', 'then', 'else'])
          if (m.containsKey(key)) here.child(key),
      if (m['dependentSchemas'] case final Map<String, Object?> dependent)
        for (final name in dependent.keys)
          here.child('dependentSchemas').child(name),
    ];
    for (final h in held) {
      final more = _evaluatedKeys(h, visiting);
      if (more == null) return null;
      keys.addAll(more);
    }
    return keys;
  }

  /// Of an `unevaluatedItems` in the schema at [node]: the keywords the
  /// analysis does not read (an `if` / `then` / `else` no Dart type says)
  /// that evaluate items not evaluated anyway: past the first [length],
  /// which the schemas on the way to them evaluate, and those the schemas
  /// that apply wherever they do evaluate ([itemsEvaluated]); in it or in
  /// a schema its `allOf`, `oneOf`, `anyOf`, references and the part of an
  /// `if` / `then` / `else` every array matches ([Conditionals.parts])
  /// reach (not past one that evaluates every item); `null` where none does
  /// (kanagata's `ifAdds`). Read [perPart] as [unreadKeys] says.
  String? _unreadItems(
    Node node,
    Set<String> visiting, {
    required bool top,
    int length = 0,
    bool perPart = false,
  }) {
    final here = document.enter(node);
    if (!visiting.add(here.key)) return null;
    final m = here.map;
    if (m == null) return null;
    final anyway = itemsEvaluated(here, top: top);
    if (anyway.rest) return null;
    final evaluated = anyway.length > length ? anyway.length : length;
    // An if / then / else a Dart type says evaluates in the part every
    // array matches, as allOf does.
    final apart =
        perPart && conditionals.asks(m) && conditionals.of(here, m) == null;
    if (!apart &&
        m.containsKey('if') &&
        conditionals.of(here, m) == null &&
        [
          'if',
          if (m.containsKey('then')) 'then',
          if (m.containsKey('else')) 'else',
        ].any((k) => _addsItems(here.child(k), evaluated))) {
      return 'if / then / else';
    }
    final reached = <(Node, bool)>[
      if (m[r'$ref'] case final String ref)
        (document.resolve(here, ref), false),
      if (m[r'$dynamicRef'] case final String ref)
        (references.dynamicReach(here, ref).node, false),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (m[key] case final List<Object?> members)
          for (var i = 0; i < members.length; i++)
            (here.child(key).child('$i'), perPart && key == 'allOf'),
      for (final part in conditionals.parts(here, m, Kind.array)) (part, false),
      if (apart)
        for (final key in const ['if', 'then', 'else'])
          if (m.containsKey(key)) (here.child(key), false),
    ];
    for (final (r, inParts) in reached) {
      final unread = _unreadItems(
        r,
        visiting,
        top: false,
        length: evaluated,
        perPart: inParts,
      );
      if (unread != null) return unread;
    }
    return null;
  }

  /// Whether the `contains` of the schema at [here] may evaluate an item:
  /// it is there, and an item may match it (`maxContains` is not 0).
  bool matchesItems(Node here) {
    final contains = here.member('contains');
    return _version.isJsonSchema &&
        contains != null &&
        contains.value != false &&
        countOf(here.child('maxContains').value) != 0;
  }

  /// Whether the schema at [node] may evaluate items past the first
  /// [length]: by a longer `prefixItems`, `items`, `unevaluatedItems` or
  /// `contains`, in it or in the schemas its applicators hold for the value
  /// itself.
  bool _addsItems(Node node, int length) {
    final here = document.enter(node);
    final prefixItems = here.child('prefixItems').list;
    if ((prefixItems != null && prefixItems.length > length) ||
        here.member('items') != null ||
        here.member('unevaluatedItems') != null ||
        matchesItems(here) ||
        here.member(r'$dynamicRef') != null) {
      return true;
    }
    final held = <Node>[
      if (here.child(r'$ref').value case final String ref)
        document.resolve(here, ref),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (here.child(key).list case final members?)
          for (var i = 0; i < members.length; i++) here.child(key).child('$i'),
      if (here.member('if') != null)
        for (final key in const ['if', 'then', 'else']) ?here.member(key),
    ];
    return held.any((h) => _addsItems(h, length));
  }

  /// What the schema at [node] evaluates of the items of an array wherever
  /// it matches (kanagata's `evaluates`, for items): its own
  /// `unevaluatedItems` too unless it is the schema they are read for
  /// ([top]).
  ItemsEvaluated itemsEvaluated(Node node, {required bool top}) {
    final ev = ItemsEvaluated();
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return ev;
    for (final target in refuter.targets(here)) {
      ev.add(itemsEvaluated(target.node, top: false));
    }
    if (m['prefixItems'] case final List<Object?> pi
        when pi.length > ev.length) {
      ev.length = pi.length;
    }
    ev.rest =
        ev.rest ||
        m.containsKey('items') ||
        (!top && m.containsKey('unevaluatedItems'));
    if (matchesItems(here)) ev.contained.add(here);
    if (m['allOf'] case final List<Object?> members) {
      for (var i = 0; i < members.length; i++) {
        ev.add(itemsEvaluated(here.child('allOf').child('$i'), top: false));
      }
    }
    // So does the part of an if / then / else every array matches.
    for (final part in conditionals.parts(here, m, Kind.array)) {
      ev.add(itemsEvaluated(part, top: false));
    }
    for (final key in const ['oneOf', 'anyOf']) {
      if (m[key] case final List<Object?> members) {
        for (var i = 0; i < members.length; i++) {
          ev.branches.add(
            itemsEvaluated(here.child(key).child('$i'), top: false),
          );
        }
      }
    }
    return ev;
  }

  /// [nodes] in document order: the same however they were gathered.
  List<Node> inDocumentOrder(List<Node> nodes) {
    if (nodes.length < 2) return nodes;
    return [...nodes]..sort(
      (a, b) => comparePlaces(document.placeOf(a.at), document.placeOf(b.at)),
    );
  }
}

/// What a schema evaluates of the items of an array wherever it matches
/// (kanagata's `Evaluated`, for items): the first [length], every one
/// ([rest]), those the `contains` of the schemas [contained] match; and
/// what its `oneOf` / `anyOf` members evaluate where they match
/// ([branches]).
final class ItemsEvaluated {
  /// How many items from the first it evaluates.
  int length = 0;

  /// Whether it evaluates every item.
  bool rest = false;

  /// The schemas whose `contains` evaluates the items it matches.
  final List<Node> contained = [];

  /// What its `oneOf` / `anyOf` members evaluate where they match.
  final List<ItemsEvaluated> branches = [];

  /// Adds what [other] evaluates.
  void add(ItemsEvaluated other) {
    if (other.length > length) length = other.length;
    rest = rest || other.rest;
    contained.addAll(other.contained);
    branches.addAll(other.branches);
  }

  /// Whether it evaluates an item past [prefix] somewhere: itself or where
  /// a branch matches.
  bool evaluatesPast(List<List<Node>> prefix) =>
      rest ||
      length > prefix.length ||
      contained.isNotEmpty ||
      branches.any((b) => b.evaluatesPast(prefix));

  /// Whether what evaluates the items of a value it is read for makes more
  /// than 1000 cases (kanagata's `itemCases`): where it matches, and where
  /// each set of branches whose `contains` evaluates and one other branch
  /// match.
  bool get manyCases {
    final branches = _branchCounting(this, contained: false);
    final counting = branches.where((c) => c).length;
    if (counting == 0) return false;
    var size = branches.length - counting + 1;
    for (var i = 0; i < counting && size <= 1000; i++) {
      size *= 2;
    }
    return size > 1000;
  }
}

/// Each branch of [ev], at any depth, as whether a `contains` evaluates
/// where it matches: its own, or one of the branches it is in
/// ([contained]) (kanagata's `evaluatingItems`).
List<bool> _branchCounting(ItemsEvaluated ev, {required bool contained}) => [
  for (final b in ev.branches) ...[
    contained || b.contained.isNotEmpty,
    ..._branchCounting(b, contained: contained || b.contained.isNotEmpty),
  ],
];
