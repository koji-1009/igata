/// Which counts of `contains` an array schema's Dart type owes a warning:
/// those but for which the schema admits an array of a length it admits
/// (design.md: contains / maxContains は意味で帰属させる). Read over arrays
/// whose items are of classes: what a value of each matches of the item
/// schemas (`prefixItems`, `items`, `contains` and `unevaluatedItems`
/// items), by the schemas' ids.
library;

/// What a schema asks of arrays and what it evaluates of their items.
final class ItemRule {
  /// Creates a rule.
  const ItemRule({
    this.never = false,
    this.prefix = const [],
    this.items,
    this.unevaluated,
    this.holder,
    this.minItems,
    this.maxItems,
    this.parts = const [],
    this.groups = const [],
    this.nots = const [],
    this.conditional,
  });

  /// The rule of a schema no array matches.
  static const none = ItemRule(never: true);

  /// The rule of a schema every array matches, evaluating no item.
  static const any = ItemRule();

  /// Whether no array matches it.
  final bool never;

  /// Its `prefixItems`, a schema by position: each evaluates its item.
  final List<int> prefix;

  /// Its `items`: every item past [prefix] matches it, and is evaluated.
  final int? items;

  /// Its own `unevaluatedItems`: the items nothing else in it evaluates
  /// match it, and every item is evaluated.
  final int? unevaluated;

  /// Its `contains`.
  final ItemHolder? holder;

  /// `minItems`.
  final int? minItems;

  /// `maxItems`.
  final int? maxItems;

  /// The schemas that read the array with it: `allOf` members and what its
  /// references reach.
  final List<ItemRule> parts;

  /// Its `anyOf` and `oneOf`, each the rules of its members: one at least
  /// matches, and those that match evaluate (a `oneOf`'s exclusion is no
  /// count's).
  final List<List<ItemRule>> groups;

  /// Its `not`: it does not match, and evaluates nothing.
  final List<ItemRule> nots;

  /// Its `if`, `then` and `else`: `then` where `if` matches, which both
  /// evaluate, and `else` where it does not.
  final (ItemRule, ItemRule?, ItemRule?)? conditional;
}

/// A `contains`: the schema an item matches it by, and how many match, from
/// [min] to [max]. It evaluates the items that match unless [max] is 0.
final class ItemHolder {
  /// Creates a holder.
  const ItemHolder(this.key, this.schema, this.min, this.max);

  /// The key of the schema that has it.
  final String key;

  /// The id of its schema.
  final int schema;

  /// `minContains`, 1 where it is not given.
  final int min;

  /// `maxContains`.
  final int? max;
}

/// The counts of the `contains` of [ItemCounts.top] its Dart type owes a
/// warning: [contains] for its `minContains` (and where [max] is owed and
/// which items match it the item schemas do not decide), [max] for its
/// `maxContains`.
typedef OwedCounts = ({bool contains, bool max});

/// Reads the `contains` of a schema with an `unevaluatedItems`.
final class ItemCounts {
  /// Reads [top], whose `unevaluatedItems` is the schema [unevaluated], over
  /// items of [classes]: for each, whether a value of it matches each item
  /// schema, by id.
  ItemCounts(this.top, this.unevaluated, this.classes);

  /// The rule of the schema.
  final ItemRule top;

  /// The id of its `unevaluatedItems`.
  final int unevaluated;

  /// The classes of items.
  final List<List<bool>> classes;

  /// The most arrays read; past them none is read.
  static const _most = 20000;

  /// The classes an item past the longest `prefixItems` can be.
  List<int> _rest = const [];

  /// Each of [_rest], as bits.
  int _allRest = 0;

  /// The counts and lengths the rules ask, on the scale read.
  final Map<int, int> _scale = {};

  /// The count or length [n] a rule asks, on the scale read.
  int _scaled(int n) => _scale[n] ?? n;

  /// The counts owed a warning, by the key of the schema with the
  /// `contains`; `null` where the arrays to read are too many.
  Map<String, OwedCounts>? owed() {
    final holders = <String, ItemHolder>{};
    final prefixAt = <Set<int>>[];
    final evaluatingAt = <Set<int>>[];
    final evaluating = <int>{unevaluated};
    final prefixed = <int>{};
    final bounds = <int>{};
    void read(ItemRule r, {required bool evaluates}) {
      for (var i = 0; i < r.prefix.length; i++) {
        if (prefixAt.length <= i) {
          prefixAt.add({});
          evaluatingAt.add({});
        }
        prefixAt[i].add(r.prefix[i]);
        prefixed.add(r.prefix[i]);
        if (evaluates) evaluatingAt[i].add(r.prefix[i]);
      }
      if (evaluates) {
        if (r.items case final s?) evaluating.add(s);
        if (r.unevaluated case final s?) evaluating.add(s);
        if (r.holder case final h? when h.max != 0) evaluating.add(h.schema);
      }
      if (r.holder case final h?) {
        holders.putIfAbsent(h.key, () => h);
        bounds.addAll([h.min, ?h.max]);
      }
      bounds.addAll([?r.minItems, ?r.maxItems]);
      for (final p in r.parts) {
        read(p, evaluates: evaluates);
      }
      for (final g in r.groups) {
        for (final member in g) {
          read(member, evaluates: evaluates);
        }
      }
      for (final n in r.nots) {
        read(n, evaluates: false);
      }
      if (r.conditional case (final c, final t, final e)?) {
        for (final part in [c, ?t, ?e]) {
          read(part, evaluates: evaluates);
        }
      }
    }

    read(top, evaluates: true);
    final positions = prefixAt.length;
    // An item of a class nothing evaluates is in no array admitted, with a
    // count or without; of those left, classes alike where an item is read
    // are one.
    List<int> classesOf(Set<int> evaluators, Set<int> unread) {
      final out = <int>[];
      for (var c = 0; c < classes.length; c++) {
        if (!evaluators.any((s) => classes[c][s])) continue;
        bool alike(int o) {
          for (var s = 0; s < classes[c].length; s++) {
            if (!unread.contains(s) && classes[c][s] != classes[o][s]) {
              return false;
            }
          }
          return true;
        }

        if (!out.any(alike)) out.add(c);
      }
      return out;
    }

    final at = [
      for (var i = 0; i < positions; i++)
        classesOf({
          ...evaluatingAt[i],
          ...evaluating,
        }, prefixed.difference(prefixAt[i])),
    ];
    _rest = classesOf(evaluating, prefixed);
    if (positions > 30 || _rest.length > 30) return null;
    _allRest = (1 << _rest.length) - 1;
    // Counts and lengths are read on a scale whose steps past what the
    // prefix and an item of each class make are that long: they ask the
    // same of the arrays, whose items differ only in how many.
    final step = positions + _rest.length + 2;
    var bound = 0;
    var scaled = 0;
    for (final n in bounds.toList()..sort()) {
      scaled += n - bound < step ? n - bound : step;
      bound = n;
      _scale[n] = scaled;
    }
    // Past this length an array admitted, owed or not is one shorter is too.
    var longest = positions + _rest.length * (scaled + 1);
    if (scaled + 1 > longest) longest = scaled + 1;
    final restLength = longest - positions;
    // How many arrays there are to read.
    var size = 0;
    var prefixes = 1;
    for (var i = 0; i < positions && size <= _most; i++) {
      size += prefixes;
      prefixes *= at[i].length;
      if (prefixes > _most) return null;
    }
    var spreads = 1;
    for (var c = 1; c <= _rest.length && spreads <= _most; c++) {
      spreads = spreads * (restLength + c) ~/ c;
    }
    size += prefixes * spreads;
    if (size > _most) return null;
    final arrays = <_Items>[];
    void spread(List<int> pre, List<int> counts, int c, int left) {
      if (c == _rest.length) {
        arrays.add(_Items(pre, List.of(counts)));
        return;
      }
      for (var n = 0; n <= left; n++) {
        counts[c] = n;
        spread(pre, counts, c + 1, left - n);
      }
      counts[c] = 0;
    }

    void prefix(List<int> pre) {
      if (pre.length == positions) {
        spread(pre, List.filled(_rest.length, 0), 0, restLength);
        return;
      }
      arrays.add(_Items(pre, List.filled(_rest.length, 0)));
      for (final c in at[pre.length]) {
        prefix([...pre, c]);
      }
    }

    prefix(const []);
    final admitted = [for (final a in arrays) _admits(a, null)];
    final admittedLengths = {
      for (var i = 0; i < arrays.length; i++)
        if (admitted[i]) arrays[i].length,
    };
    bool owes(String key, {required bool max}) {
      for (var i = 0; i < arrays.length; i++) {
        final a = arrays[i];
        if (!admitted[i] &&
            admittedLengths.contains(a.length) &&
            _admits(a, (key, max))) {
          return true;
        }
      }
      return false;
    }

    // Whether the item schemas decide which items match the schema [s]:
    // each value an item schema admits matches it, or none.
    bool decides(int s) => evaluating.union(prefixed).every((e) {
      if (e == s) return true;
      bool? matches;
      for (final c in classes) {
        if (!c[e]) continue;
        if (matches != null && matches != c[s]) return false;
        matches = c[s];
      }
      return true;
    });

    return {
      for (final h in holders.values)
        h.key: () {
          final max = h.max != null && owes(h.key, max: true);
          final contains =
              (h.min > 0 &&
                  (h.max == null || h.min <= h.max!) &&
                  owes(h.key, max: false)) ||
              (max && !decides(h.schema));
          return (contains: contains, max: max);
        }(),
    };
  }

  /// Whether the schema admits the array [a], with the count of the
  /// `contains` [relaxed] names left out (its `maxContains` where its
  /// second is `true`, else its `minContains`).
  bool _admits(_Items a, (String, bool)? relaxed) {
    final e = _evaluate(top, a, relaxed);
    return e != null && _covers(a, e, unevaluated);
  }

  /// Whether each item of [a] that [evaluated] does not have matches the
  /// schema [s].
  bool _covers(_Items a, _Evaluated evaluated, int s) {
    for (var i = 0; i < a.pre.length; i++) {
      if (evaluated.pre & (1 << i) == 0 && !classes[a.pre[i]][s]) return false;
    }
    for (var c = 0; c < _rest.length; c++) {
      if (a.counts[c] > 0 &&
          evaluated.rest & (1 << c) == 0 &&
          !classes[_rest[c]][s]) {
        return false;
      }
    }
    return true;
  }

  /// What [r] evaluates of [a] where it matches it; `null` where it does
  /// not.
  _Evaluated? _evaluate(ItemRule r, _Items a, (String, bool)? relaxed) {
    if (r.never) return null;
    final length = a.length;
    if (r.minItems case final n? when length < _scaled(n)) return null;
    if (r.maxItems case final n? when length > _scaled(n)) return null;
    final lp = a.pre.length;
    var pre = 0;
    var rest = 0;
    for (var i = 0; i < r.prefix.length && i < lp; i++) {
      if (!classes[a.pre[i]][r.prefix[i]]) return null;
      pre |= 1 << i;
    }
    if (r.items case final s?) {
      for (var i = r.prefix.length; i < lp; i++) {
        if (!classes[a.pre[i]][s]) return null;
        pre |= 1 << i;
      }
      for (var c = 0; c < _rest.length; c++) {
        if (a.counts[c] > 0 && !classes[_rest[c]][s]) return null;
      }
      rest = _allRest;
    }
    if (r.holder case final h?) {
      var count = 0;
      var matchedPre = 0;
      var matchedRest = 0;
      for (var i = 0; i < lp; i++) {
        if (classes[a.pre[i]][h.schema]) {
          count++;
          matchedPre |= 1 << i;
        }
      }
      for (var c = 0; c < _rest.length; c++) {
        if (classes[_rest[c]][h.schema]) {
          count += a.counts[c];
          matchedRest |= 1 << c;
        }
      }
      final (key, max) = relaxed ?? ('', false);
      final atLeast = key == h.key && !max ? 0 : _scaled(h.min);
      final atMost = key == h.key && max || h.max == null
          ? null
          : _scaled(h.max!);
      if (count < atLeast || (atMost != null && count > atMost)) return null;
      if (h.max != 0) {
        pre |= matchedPre;
        rest |= matchedRest;
      }
    }
    for (final p in r.parts) {
      final e = _evaluate(p, a, relaxed);
      if (e == null) return null;
      pre |= e.pre;
      rest |= e.rest;
    }
    for (final g in r.groups) {
      var any = false;
      for (final member in g) {
        final e = _evaluate(member, a, relaxed);
        if (e == null) continue;
        any = true;
        pre |= e.pre;
        rest |= e.rest;
      }
      if (!any) return null;
    }
    for (final n in r.nots) {
      if (_evaluate(n, a, relaxed) != null) return null;
    }
    if (r.conditional case (final c, final t, final e)?) {
      final cond = _evaluate(c, a, relaxed);
      if (cond != null) {
        pre |= cond.pre;
        rest |= cond.rest;
      }
      final applied = cond != null ? t : e;
      if (applied case final part?) {
        final p = _evaluate(part, a, relaxed);
        if (p == null) return null;
        pre |= p.pre;
        rest |= p.rest;
      }
    }
    if (r.unevaluated case final u?) {
      if (!_covers(a, _Evaluated(pre, rest), u)) return null;
      pre = (1 << lp) - 1;
      rest = _allRest;
    }
    return _Evaluated(pre, rest);
  }
}

/// An array read: the classes of its first items, as many as the longest
/// `prefixItems` at most ([pre]), and how many items of each class follow
/// them ([counts], by [ItemCounts._rest]).
final class _Items {
  _Items(this.pre, this.counts)
    : length = pre.length + counts.fold(0, (a, b) => a + b);

  final List<int> pre;
  final List<int> counts;
  final int length;
}

/// The items a rule evaluates: of the first, by position ([pre]), and of
/// those past them, by class ([rest]), as bits.
final class _Evaluated {
  const _Evaluated(this.pre, this.rest);

  final int pre;
  final int rest;
}
