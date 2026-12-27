/// `contains`: what a Dart list says of the items it matches, and the items
/// an `unevaluatedItems` beside it types ([ItemCounts]). Read from the
/// document alone.
library;

import '../../loader/document.dart';
import '../item_counts.dart';
import '../keyword_sets.dart';
import '../refutation.dart';
import '../semantics_ir.dart';
import '../value_sets.dart';
import '../values.dart';
import 'evaluations.dart';
import 'keywords.dart';

/// Reads what `contains` says of arrays.
final class Contains(
  /// What schemas do not admit.
  final Refuter refuter,

  /// What evaluates the items of a value.
  final Evaluations evaluations,
) {
  /// The document.
  Document get document => refuter.document;

  Acceptance get _acceptance => refuter.acceptance;

  Listing get _listing => refuter.listing;

  /// What the `contains` and `maxContains` that [facet] reads ask, by key
  /// ([Document.scopedKey]): the `contains`, and how many items match it, from
  /// `minContains` to `maxContains`.
  final _asked = <String, (Node contains, int min, int? max)>{};

  /// [own], the array the keywords of the schema [m] at [node] say, with
  /// what its `contains` asks: from `minContains` (1 where it is not given)
  /// to `maxContains` items that match it. A Dart type says how many where
  /// every item matches; that none does where what `contains` admits is
  /// said; with `maxContains: 0`, how long the array is where its
  /// `unevaluatedItems: false` closes it past the prefix and which prefix
  /// items match is told; and which where one item matches it in a closed
  /// tuple, which the lowering reads. An `unevaluatedItems: false` beside
  /// it, with nothing else that evaluates, makes the items past the prefix
  /// those `contains` admits. A warning where it says more.
  ArrayFacet facet(Node node, Map<String, Object?> m, ArrayFacet own) {
    final containsNode = node.child('contains');
    final min = countOf(m['minContains']) ?? 1;
    final max = countOf(m['maxContains']);
    var minItems = own.minItems;
    var maxItems = own.maxItems;
    var matchless = false;
    final contains = <Node>[];
    final within = <ItemsWithin>[];
    var unsaid = const <Node>[];
    int? atLeast(int? x, int y) => x == null || y > x ? y : x;
    int? atMost(int? x, int? y) => x == null ? y : (y == null || x < y ? x : y);
    if (max != null && min > max) {
      matchless = true;
    } else if (refuter.admitsEvery(containsNode)) {
      // Every item matches: the length is from min to max.
      if (min > 0) minItems = atLeast(minItems, min);
      maxItems = atMost(maxItems, max);
    } else if (max == 0 && _notContained(node, m, own, within)) {
      // None matches: the items are those contains does not admit.
    } else if (max == 0 ? _endedAt(own.prefix, containsNode) : null
        case final length?) {
      maxItems = atMost(maxItems, length);
    } else if (max == 0 ? _closedPrefixMarks(node, own, containsNode) : null
        case final closedMarks?) {
      // The array ends before the first prefix item that matches it.
      final (lo, hi) = _containsCount(closedMarks, min, max);
      minItems = atLeast(minItems, lo);
      maxItems = atMost(maxItems, hi);
    } else if (min == 1 && max == null && _closedTuple(own)) {
      contains.add(containsNode);
    } else if (min > 0 || max != null) {
      // No Dart type says it here; an `unevaluatedItems` around it can say
      // it, which the lowering warns where none does.
      unsaid = [containsNode, if (max != null) node.child('maxContains')];
    }
    for (final keyword in [containsNode, ...unsaid]) {
      _asked[document.scopedKey(keyword)] = (containsNode, min, max);
    }
    return ArrayFacet(
      items: own.items,
      prefix: own.prefix,
      closed: own.closed,
      evaluatesRest: own.evaluatesRest,
      unevaluated: own.unevaluated,
      // It evaluates the items that match it, where one can.
      holders: evaluations.matchesItems(node) ? [node] : const [],
      unsaid: unsaid,
      asked: [AskedContains(containsNode)],
      said: own.said,
      minItems: minItems,
      maxItems: maxItems,
      contains: contains,
      within: within,
      matchless: matchless,
    );
  }

  /// Whether [keyword], a `contains` [ArrayFacet.unsaid] lists, asks for one
  /// matching item at least, with no `maxContains` beside it: it is said in a
  /// closed tuple the parts it is met with make.
  bool once(Node keyword) {
    final (_, min, max) = _asked[document.scopedKey(keyword)]!;
    return min == 1 && max == null;
  }

  /// The `contains` that [keyword], a `contains` or `maxContains`
  /// [ArrayFacet.unsaid] lists, is of, where no item is to match it
  /// (`maxContains: 0`, `minContains: 0`); `null` where some may.
  Node? noneOf(Node keyword) {
    final (contains, _, max) = _asked[document.scopedKey(keyword)]!;
    return max == 0 ? contains : null;
  }

  /// Whether [value], one a schema lists, does not meet what the `contains`
  /// of [array] ask ([ArrayFacet.asked]).
  bool rejects(ArrayFacet array, Object? value) =>
      _rejectsOne(array.asked, value);

  /// Whether [value] does not meet one of [asked].
  bool _rejectsOne(List<Asked> asked, Object? value) => asked.any(
    (a) => switch (a) {
      AskedContains(:final contains) => admits(contains, value) == false,
      AskedAnyOf(:final members) => members.every((m) => _rejectsOne(m, value)),
    },
  );

  /// Whether as many items of [value], one a schema lists, match [keyword], a
  /// `contains` or `maxContains`, as it asks; `null` where that is not decided.
  /// A value that is no array passes it.
  bool? admits(Node keyword, Object? value) {
    if (value is! List<Object?>) return true;
    final (contains, min, max) = _asked[document.scopedKey(keyword)]!;
    final verdicts = [
      for (final x in value) _acceptance.acceptsAt(contains, x),
    ];
    final least = verdicts.where((v) => v == true).length;
    final most = verdicts.where((v) => v != false).length;
    if (most < min || (max != null && least > max)) return false;
    return least >= min && (max == null || most <= max) ? true : null;
  }

  /// Whether [keyword], a `contains` or `maxContains` of [array], says no more
  /// than a length, which is no warning: every array of some lengths meets it,
  /// and none of the others does, as whether an item matches is told by its
  /// place. ([ItemCounts] tells it by what the items are, for an
  /// `unevaluatedItems`.) A `contains` says more where its `maxContains` does.
  bool lengthOnly(ArrayFacet array, Node keyword) {
    final (contains, min, max) = _asked[document.scopedKey(keyword)]!;
    final marks = [for (final p in array.prefix) _marked(p, contains)];
    final rest = array.closed ? false : _marked(array.items, contains);
    final shortest = array.minItems ?? 0;
    final longest = array.maxItems;
    // From which length on [count] items match in every array ([sure]) or
    // may in one; `null` where they do at none.
    int? lengthOf(int count, {required bool sure}) {
      bool matches(bool? mark) => sure ? mark == true : mark != false;
      var length = 0;
      var left = count;
      while (left > 0 && length < marks.length) {
        if (matches(marks[length])) left--;
        length++;
      }
      return left == 0 || matches(rest) ? length + left : null;
    }

    if (max != null) {
      final more = lengthOf(max + 1, sure: false);
      if (more != null &&
          (shortest >= more ||
              (longest == null || longest >= more) &&
                  lengthOf(max + 1, sure: true) != more)) {
        return false;
      }
    }
    if (keyword.key != contains.key) return true;
    final enough = lengthOf(min, sure: true);
    return enough != null &&
        (longest == null || longest >= enough) &&
        (shortest >= enough || lengthOf(min, sure: false) == enough);
  }

  /// Whether an item that meets [schemas] matches the schema [contains]:
  /// also where one of them says the same, a `$ref` and a `$dynamicRef` in it
  /// reaching the same; `null` where that is not told.
  bool? _marked(List<Node> schemas, Node contains) {
    if (contains.value == false) return false;
    final same = schemas.any(
      (s) =>
          s.file == contains.file &&
          s.base == contains.base &&
          jsonEquals(s.value, contains.value) &&
          document.reachSame(s, contains),
    );
    return same ? true : _itemMark(schemas, contains);
  }

  /// [a], the array facet of a schema whose parts are met, as the schemas
  /// it is met with see it: its `unevaluatedItems` types the items past
  /// those its parts evaluate, each of which matches it or a `contains`
  /// that evaluates it (`ItemsAnyOf`). Where one `contains` alone evaluates
  /// them and the keyword admits none, they match that `contains`, and
  /// where the `contains` is one of the schema's (not another `anyOf`
  /// member's) and whether each item before them matches it is told, its
  /// `minContains` and `maxContains` bound the length. The facet evaluates
  /// every item then: the `contains` it has are nothing to an
  /// `unevaluatedItems` around it, and those the keyword says are no
  /// warning.
  ArrayFacet evaluated(ArrayFacet a) {
    final schemas = a.unevaluated!;
    var items = a.items;
    var closed = a.closed;
    var minItems = a.minItems;
    var maxItems = a.maxItems;
    var contains = a.contains;
    var anyOf = a.anyOf;
    if (schemas.isNotEmpty && !a.evaluatesAll) {
      final none = schemas.any((s) => s.value == false);
      final holders = evaluations.inDocumentOrder(
        ArrayFacet.joinNodes(a.holders, a.branchHolders),
      );
      if (holders.isEmpty) {
        if (none) {
          closed = true;
        } else {
          items = schemas;
        }
      } else if (none && holders.length == 1) {
        final h = holders.single;
        final c = h.child('contains');
        items = [c];
        final marks = a.holders.any((x) => x.key == h.key)
            ? _itemMarks(a.prefix, c)
            : null;
        if (marks != null) {
          final m = h.map!;
          final (lo, hi) = _containsCount(
            marks,
            countOf(m['minContains']) ?? 1,
            countOf(m['maxContains']),
          );
          if (minItems == null || lo > minItems) minItems = lo;
          if (hi != null && (maxItems == null || hi < maxItems)) maxItems = hi;
        }
        // Said, it asks for no item at one place.
        if (a.said.contains(c.key)) contains = _withoutKeys(contains, {c.key});
      } else {
        anyOf = [
          ...anyOf,
          ItemsAnyOf(a.prefix.length, [
            for (final h in holders) [h.child('contains')],
            if (!none) schemas,
          ]),
        ];
      }
    }
    return ArrayFacet(
      items: items,
      prefix: a.prefix,
      closed: closed,
      evaluatesRest: true,
      unsaid: _withoutKeys(a.unsaid, a.said),
      asked: a.asked,
      anyOf: anyOf,
      minItems: minItems,
      maxItems: maxItems,
      contains: contains,
      within: a.within,
      matchless: a.matchless,
      conditional: a.conditional,
    );
  }

  /// Of the schema at [node], whose [own] array its `unevaluatedItems:
  /// false` closes past those its keywords evaluate: whether each prefix
  /// item matches the schema [contains], where nothing evaluates an item
  /// past the prefix and that is told ([_itemMarks]); `null` otherwise.
  List<bool>? _closedPrefixMarks(Node node, ArrayFacet own, Node contains) {
    if (own.unevaluated case [final u] when u.value == false) {
      if (evaluations
          .itemsEvaluated(node, top: true)
          .evaluatesPast(own.prefix)) {
        return null;
      }
      return _itemMarks(own.prefix, contains);
    }
    return null;
  }

  /// Adds to [within] what `maxContains: 0` leaves of the items, where it
  /// is said: of the values `contains` does not admit, or, where `items`
  /// lists the values, of those it rejects past any `prefixItems` (whose
  /// items need not be values `items` lists), none of which can match it.
  /// Whether it is said.
  bool _notContained(
    Node node,
    Map<String, Object?> m,
    ArrayFacet own,
    List<ItemsWithin> within,
  ) {
    final containsNode = node.child('contains');
    final left = refuter.refuted(containsNode, const []);
    if (left != null) {
      within.add(ItemsWithin(0, left, containsNode.at));
      return true;
    }
    if (!m.containsKey('items')) return false;
    final values = _listing.listed(node.child('items'));
    if (values == null) return false;
    final verdicts = [
      for (final v in values) _acceptance.acceptsAt(containsNode, v),
    ];
    if (verdicts.contains(null)) return false;
    if (own.prefix.isNotEmpty) {
      final marks = _itemMarks(own.prefix, containsNode);
      if (marks == null || marks.contains(true)) return false;
    }
    within.add(
      ItemsWithin(
        own.prefix.length,
        ValueSet(
          values: [
            for (var i = 0; i < values.length; i++)
              if (verdicts[i] == false) values[i],
          ],
        ),
        containsNode.at,
      ),
    );
    return true;
  }

  /// How many items an array has at most where none may match the schema
  /// [contains]: those before the first of [prefix] that matches it always,
  /// where none of them ever does; `null` where that is not told.
  int? _endedAt(List<List<Node>> prefix, Node contains) {
    for (final (i, schemas) in prefix.indexed) {
      final mark = _marked(schemas, contains);
      if (mark != false) return mark == null ? null : i;
    }
    return null;
  }

  /// [array], the arrays of several schemas met, ended before the position
  /// that a `contains` of one, which no item is to match, admits every value
  /// of ([_endedAt]): another has the positions.
  ArrayFacet ended(ArrayFacet array) {
    var most = array.maxItems;
    for (final keyword in array.unsaid) {
      final contains = noneOf(keyword);
      final end = contains == null ? null : _endedAt(array.prefix, contains);
      if (end != null && (most == null || end < most)) most = end;
    }
    return most == array.maxItems ? array : array.withMaxItems(most);
  }

  /// Whether each item of [prefix] (the schemas each meets) matches the
  /// schema [contains] ([_itemMark]); `null` where some is not told.
  List<bool>? _itemMarks(List<List<Node>> prefix, Node contains) {
    final marks = <bool>[];
    for (final schemas in prefix) {
      final m = _itemMark(schemas, contains);
      if (m == null) return null;
      marks.add(m);
    }
    return marks;
  }

  /// Whether an item that meets [schemas] matches the schema [contains],
  /// where that is told: as [contains] admits every value or none, as the
  /// kinds the item and it admit meet nowhere, as [contains] says only kinds
  /// the item's are within, or as every value an item's schema lists is or is
  /// not admitted. It reads no schema's type, which can be the array's own,
  /// still being read. [contains] is not `false`, which matches no item:
  /// `maxContains: 0` beside it says nothing ([_notContained]).
  bool? _itemMark(List<Node> schemas, Node contains) {
    if (refuter.admitsEvery(contains)) return true;
    final s = document.enter(contains).map!;
    final kinds = _listing.kindsAtMost(contains);
    var itemKinds = Kind.all;
    for (final n in schemas) {
      itemKinds &= _listing.kindsAtMost(n);
    }
    if (itemKinds & kinds == 0) return false;
    final kindOnly = s.keys.every((k) => k == 'type' || isAnnotation(k));
    if (kindOnly && itemKinds & ~kinds == 0) return true;
    for (final n in schemas) {
      final values = _listing.listed(n);
      if (values == null) continue;
      final verdicts = [for (final v in values) _acceptance.accepts(s, v)];
      if (verdicts.every((v) => v == true)) return true;
      if (verdicts.every((v) => v == false)) return false;
    }
    return null;
  }

  /// Of the schema at [node], whose `unevaluatedItems` is read: the
  /// `contains` and `maxContains` of its parts that no array its Dart type
  /// admits and it rejects is owed to ([ItemCounts]), by key; none where
  /// the arrays or classes of items to read are too many.
  Set<String> unowedCounts(Node node) {
    final here = document.enter(node);
    final ids = _ItemIds();
    final top = _itemRule(here, ids, top: true);
    final unevaluated = ids.of(here.child('unevaluatedItems'));
    final classes = _itemClasses(ids.nodes);
    if (classes == null) return const {};
    final owed = ItemCounts(top, unevaluated, classes).owed();
    if (owed == null) return const {};
    return {
      for (final MapEntry(key: key, value: counts) in owed.entries) ...[
        if (!counts.contains) ids.holders[key]!.child('contains').key,
        if (!counts.max) ids.holders[key]!.child('maxContains').key,
      ],
    };
  }

  /// The rule of the schema at [node] for [ItemCounts], its item schemas
  /// and holders of `contains` in [ids]: its own `unevaluatedItems` too
  /// unless it is the schema they are read for ([top]). Read in 3.1 and 3.2
  /// alone, which have `unevaluatedItems`.
  ItemRule _itemRule(Node node, _ItemIds ids, {required bool top}) {
    if (node.value == false) return ItemRule.none;
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return ItemRule.any;
    if (_listing.kindsAtMost(here) & Kind.array == 0) return ItemRule.none;
    ItemRule rule(Node at) => _itemRule(at, ids, top: false);
    final parts = [
      for (final target in document.targets(here)) rule(target.node),
    ];
    List<ItemRule> members(String key) => [
      if (m[key] case final List<Object?> list)
        for (var i = 0; i < list.length; i++) rule(here.child(key).child('$i')),
    ];
    ItemHolder? holder;
    if (m.containsKey('contains')) {
      ids.holders[here.key] = here;
      holder = ItemHolder(
        here.key,
        ids.of(here.child('contains')),
        countOf(m['minContains']) ?? 1,
        countOf(m['maxContains']),
      );
    }
    return ItemRule(
      prefix: [
        if (m['prefixItems'] case final List<Object?> pi)
          for (var i = 0; i < pi.length; i++)
            ids.of(here.child('prefixItems').child('$i')),
      ],
      items: m.containsKey('items') ? ids.of(here.child('items')) : null,
      unevaluated: !top && m.containsKey('unevaluatedItems')
          ? ids.of(here.child('unevaluatedItems'))
          : null,
      holder: holder,
      minItems: countOf(m['minItems']),
      maxItems: countOf(m['maxItems']),
      parts: [...parts, ...members('allOf')],
      groups: [
        for (final key in const ['oneOf', 'anyOf'])
          if (m.containsKey(key)) members(key),
      ],
      nots: [if (m.containsKey('not')) rule(here.child('not'))],
      conditional: m.containsKey('if')
          ? (
              rule(here.child('if')),
              m.containsKey('then') ? rule(here.child('then')) : null,
              m.containsKey('else') ? rule(here.child('else')) : null,
            )
          : null,
    );
  }

  /// The classes of items for [ItemCounts]: for each, whether a value of it
  /// matches each of the item schemas [schemas]. The values they list, and
  /// `null` and the booleans, are read one by one, and the others by kind;
  /// a schema that says more of one than its kind (`minLength`) is read as
  /// matching it and as not, schemas alike alike. `null` where those are
  /// too many.
  List<List<bool>>? _itemClasses(List<Node> schemas) {
    final listed = [for (final s in schemas) _listing.listed(s)];
    final kinds = [for (final s in schemas) _listing.kindsAtMost(s)];
    final contents = <Object?>[];
    final alike = <int>[];
    for (final s in schemas) {
      var i = contents.indexWhere((c) => jsonEquals(c, s.value));
      if (i < 0) {
        i = contents.length;
        contents.add(s.value);
      }
      alike.add(i);
    }
    final out = <List<bool>>[];
    var tooMany = false;
    void add(List<bool?> verdicts) {
      final open = {
        for (var j = 0; j < schemas.length; j++)
          if (verdicts[j] == null) alike[j],
      }.toList();
      if (open.length > 6) {
        tooMany = true;
        return;
      }
      for (var bits = 0; bits < 1 << open.length; bits++) {
        final c = [
          for (var j = 0; j < schemas.length; j++)
            verdicts[j] ?? bits & (1 << open.indexOf(alike[j])) != 0,
        ];
        if (!out.any((o) => _sameBools(o, c))) out.add(c);
      }
    }

    final values = <Object?>[null, true, false];
    for (final l in listed) {
      for (final x in l ?? const <Object?>[]) {
        if (!values.any((y) => jsonEquals(x, y))) values.add(x);
      }
    }
    for (final x in values) {
      add([for (final s in schemas) _acceptance.acceptsAt(s, x)]);
    }
    const others = <(int, Object)>[
      (Kind.integer, 0),
      (Kind.fraction, 0.5),
      (Kind.string, ''),
      (Kind.array, <Object?>[]),
      (Kind.object, <String, Object?>{}),
    ];
    for (final (kind, value) in others) {
      add([
        for (var j = 0; j < schemas.length; j++)
          if (kinds[j] & kind == 0 || listed[j] != null)
            false
          else if (_kindOnly(schemas[j], kind))
            _acceptance.acceptsAt(schemas[j], value)
          else
            null,
      ]);
    }
    return tooMany ? null : out;
  }

  /// Whether the schema at [node] admits every value of [kind] or none:
  /// its keywords on values of that kind are `type`, and those of the
  /// schemas its members, `not`, `if` / `then` / `else` that asks something
  /// and references hold for it. Read in 3.1 and 3.2 alone, for
  /// `unevaluatedItems`.
  bool _kindOnly(Node node, int kind) {
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return true;
    for (final target in document.targets(here)) {
      if (!_kindOnly(target.node, kind)) return false;
    }
    for (final MapEntry(key: k, value: x) in m.entries) {
      if (!refuter.keywords.says(k) || kindKeywords.contains(k)) continue;
      if (kind != Kind.object && objectKeywords.contains(k)) continue;
      if (kind != Kind.array && arrayKeywords.contains(k)) continue;
      if (kind != Kind.string && stringKeywords.contains(k)) continue;
      if (kind & Kind.number == 0 && numberKeywords.contains(k)) continue;
      final held = switch (k) {
        'allOf' || 'anyOf' || 'oneOf' when x is List<Object?> => [
          for (var i = 0; i < x.length; i++) here.child(k).child('$i'),
        ],
        'not' => [here.child(k)],
        'if' ||
        'then' ||
        'else' => [if (evaluations.conditionals.asks(m)) here.child(k)],
        _ => null,
      };
      if (held == null || !held.every((h) => _kindOnly(h, kind))) {
        return false;
      }
    }
    return true;
  }
}

/// [nodes] but those whose key is one of [keys].
List<Node> _withoutKeys(List<Node> nodes, Set<String> keys) => [
  for (final n in nodes)
    if (!keys.contains(n.key)) n,
];

/// Whether [array] is a closed tuple: one whose length has a bound.
bool _closedTuple(ArrayFacet array) =>
    !array.admitsNone && (array.closed || array.maxItems != null);

/// Whether [a] and [b] are the same.
bool _sameBools(List<bool> a, List<bool> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The fewest and most items of the arrays whose matching items are from
/// [min] to [max], where [marks] say which of the first items match and
/// every item past them does.
(int, int?) _containsCount(List<bool> marks, int min, int? max) {
  final length = marks.length;
  int matching(int n) => marks.take(n).where((m) => m).length;
  var lo = 0;
  while (lo < length && matching(lo) < min) {
    lo++;
  }
  final short = min - matching(lo);
  if (short > 0) lo += short;
  if (max == null) return (lo, null);
  var hi = length;
  while (matching(hi) > max) {
    hi--;
  }
  if (hi == length) hi += max - matching(length);
  return (lo, hi);
}

/// The item schemas and the schemas with `contains` an [ItemRule] reads,
/// by id and key.
final class _ItemIds {
  /// The item schemas, by id.
  final List<Node> nodes = [];

  /// The schemas with `contains`, by key.
  final Map<String, Node> holders = {};

  final Map<String, int> _ids = {};

  /// The id of the item schema [node].
  int of(Node node) => _ids.putIfAbsent(node.key, () {
    nodes.add(node);
    return nodes.length - 1;
  });
}
