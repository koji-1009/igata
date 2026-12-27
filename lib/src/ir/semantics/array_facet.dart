/// What a schema says of arrays: their items by position and past it, the
/// items `contains` and `unevaluatedItems` reach, and their lengths; and
/// what array facets say read from them alone.
library;

import '../../loader/document.dart';
import '../value_sets.dart';
import 'object_facet.dart';

/// The items of an array from [from] on, each one of [values]: those
/// `maxContains: 0` leaves, where what its `contains` admits is said.
final class const ItemsWithin(
  /// The first item it bounds.
  final int from,

  /// The values each item is.
  final ValueSet values,

  /// Where the `contains` is, for a warning where no Dart type says them.
  final String at,
);

/// The items of an array from [from] on, each matching one of
/// [alternatives] at least (each the schemas one item meets): those an
/// `unevaluatedItems` is left to, which a `contains` beside it evaluates
/// where they match it, and which match the `unevaluatedItems` otherwise.
final class const ItemsAnyOf(
  /// The first item it bounds.
  final int from,

  /// What each item matches one of.
  final List<List<Node>> alternatives,
);

/// What the `contains` of a schema and its parts ask of an array.
sealed class const Asked();

/// A [contains], which an array meets.
final class const AskedContains(final Node contains) extends Asked;

/// What members of an `anyOf` ask: an array meets all that one of [members]
/// at least does.
final class const AskedAnyOf(final List<List<Asked>> members) extends Asked;

/// What a schema says of arrays.
final class ArrayFacet({
  /// Schemas every item past [prefix] meets.
  final List<Node> items = const [],

  /// Schemas of the first items, by position.
  final List<List<Node>> prefix = const [],

  /// Whether no item past [prefix] is allowed (`items: false`).
  final bool closed = false,

  /// Whether a keyword that admits every item evaluates those past
  /// [prefix] (`items: true`, an `unevaluatedItems` read as `true`).
  final bool evaluatesRest = false,

  /// While the parts of the schema that says it are met: the schemas of
  /// its `unevaluatedItems`, which the items none of its parts evaluates
  /// meet (none where it admits every value). Then they type those items
  /// (`Analyzer._evaluated`): to the schemas it is met with, it evaluates
  /// every item.
  final List<Node>? unevaluated,

  /// The schemas of its parts whose `contains` evaluates the items it
  /// matches (one whose `maxContains` is not 0), for the `unevaluatedItems`
  /// of a schema they are parts of: what it is left to need not match it.
  final List<Node> holders = const [],

  /// The [holders] of the other members of an `anyOf` it is a member of:
  /// they evaluate the items they match where those members match too,
  /// which need not be where it does.
  final List<Node> branchHolders = const [],

  /// The `contains` and `maxContains` of its parts no Dart type says, but
  /// an `unevaluatedItems` around them can ([said]): the lowering warns of
  /// those left.
  final List<Node> unsaid = const [],

  /// What the `contains` ask that an array it admits meets, each of them,
  /// whether a Dart type says them or not: they are asked of the arrays a
  /// schema lists (`Contains.rejects`).
  final List<Asked> asked = const [],

  /// Of the schema whose [unevaluated] it has: the `contains` and
  /// `maxContains` of its parts that no array its Dart type admits and it
  /// rejects is owed to, by key.
  final Set<String> said = const {},

  /// What the items past those an `unevaluatedItems` is left to match one
  /// of: a `contains` beside it, or it.
  final List<ItemsAnyOf> anyOf = const [],

  /// `minItems`.
  final int? minItems,

  /// `maxItems`.
  final int? maxItems,

  /// The schemas of `contains` of which an item at least matches each, read
  /// by the lowering: of a closed tuple, where one item is at one place.
  final List<Node> contains = const [],

  /// What `maxContains: 0` leaves of the items.
  final List<ItemsWithin> within = const [],

  /// Whether no array has as many items matching its `contains` as it asks
  /// (`minContains` past `maxContains`).
  final bool matchless = false,

  /// The schemas that apply to some of the arrays and that no type here says,
  /// as [ObjectFacet.conditional], with the keys they declare inside items:
  /// their classes have them as fields of any value.
  final List<ConditionalKeys> conditional = const [],
}) {
  /// Whether it says nothing of arrays but its [conditional].
  bool get isEmpty =>
      items.isEmpty &&
      prefix.isEmpty &&
      !closed &&
      !evaluatesRest &&
      unevaluated == null &&
      asked.isEmpty &&
      anyOf.isEmpty &&
      minItems == null &&
      maxItems == null &&
      within.isEmpty &&
      !matchless;

  /// Whether it evaluates every item, so that an `unevaluatedItems` met
  /// with it types none: `items` types those past [prefix], or there are
  /// none.
  bool get evaluatesAll => items.isNotEmpty || closed || evaluatesRest;

  /// This facet with the [holders], [branchHolders], [unsaid] and [said] of
  /// [other] too, another member of an `anyOf`: an array meets what is
  /// [asked] by one of the two.
  ArrayFacet withHoldersOf(ArrayFacet other) => ArrayFacet(
    items: items,
    prefix: prefix,
    closed: closed,
    evaluatesRest: evaluatesRest,
    unevaluated: unevaluated,
    holders: joinNodes(holders, other.holders),
    branchHolders: joinNodes(branchHolders, other.branchHolders),
    unsaid: joinNodes(unsaid, other.unsaid),
    asked: _askedByOne(asked, other.asked),
    said: other.said.isEmpty ? said : {...said, ...other.said},
    anyOf: anyOf,
    minItems: minItems,
    maxItems: maxItems,
    contains: contains,
    within: within,
    matchless: matchless,
    conditional: joinConditional(conditional, other.conditional),
  );

  /// What an array that meets all of [a] or all of [b], what two members of
  /// an `anyOf` ask, meets: what both ask, as the schema around them does,
  /// and the rest of one of the two. Members joined one by one are kept side
  /// by side in one [AskedAnyOf]: every choice of one `contains` from each
  /// would double with each member.
  static List<Asked> _askedByOne(List<Asked> a, List<Asked> b) {
    final both = a.where(b.contains).toList();
    final first = [
      for (final x in a)
        if (!both.contains(x)) x,
    ];
    final second = [
      for (final x in b)
        if (!both.contains(x)) x,
    ];
    if (first.isEmpty || second.isEmpty) return both;
    return [
      ...both,
      AskedAnyOf([
        if (first case [AskedAnyOf(:final members)]) ...members else first,
        second,
      ]),
    ];
  }

  /// This facet with [others] among its [branchHolders].
  ArrayFacet withBranchHolders(List<Node> others) =>
      _with(joinNodes(branchHolders, others), conditional);

  /// This facet with [schemas] as its [conditional].
  ArrayFacet withConditional(List<ConditionalKeys> schemas) =>
      _with(branchHolders, schemas);

  /// This facet with [most] items at most.
  ArrayFacet withMaxItems(int? most) =>
      _with(branchHolders, conditional, maxItems: most);

  ArrayFacet _with(
    List<Node> branchHolders,
    List<ConditionalKeys> conditional, {
    int? maxItems,
  }) => ArrayFacet(
    items: items,
    prefix: prefix,
    closed: closed,
    evaluatesRest: evaluatesRest,
    unevaluated: unevaluated,
    holders: holders,
    branchHolders: branchHolders,
    unsaid: unsaid,
    asked: asked,
    said: said,
    anyOf: anyOf,
    minItems: minItems,
    maxItems: maxItems ?? this.maxItems,
    contains: contains,
    within: within,
    matchless: matchless,
    conditional: conditional,
  );

  /// [a] and the nodes of [b] it does not have, by key.
  static List<Node> joinNodes(List<Node> a, List<Node> b) {
    if (b.isEmpty) return a;
    if (a.isEmpty) return b;
    final keys = {for (final n in a) n.scopedKey};
    final added = [
      for (final n in b)
        if (keys.add(n.scopedKey)) n,
    ];
    return added.isEmpty ? a : [...a, ...added];
  }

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

  /// This facet with no item from the position [end] of its [prefix] on.
  ArrayFacet endedAt(int end) => ArrayFacet(
    prefix: prefix.sublist(0, end),
    closed: true,
    unsaid: unsaid,
    minItems: minItems,
    maxItems: maxItems,
    contains: contains,
    conditional: conditional,
  );

  /// What its lengths, among those from [min] to [max] too, say of its Dart
  /// type: how many of its [prefix] an array has at most, whether it has no
  /// item past them, and whether each has them all; `null` where they admit
  /// no array.
  (int, bool, bool)? typedLengths([int? min, int? max]) {
    final least = [minItems ?? 0, min ?? 0].reduce((x, y) => x > y ? x : y);
    final most = [
      ?maxItems,
      ?max,
      if (closed) prefix.length,
    ].fold<int?>(null, (x, y) => x == null || y < x ? y : x);
    if (most == null || most > prefix.length) {
      return most != null && most < least
          ? null
          : (prefix.length, false, false);
    }
    return most < least ? null : (most, true, least == most);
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

  final w = alternatives(wide);
  final n = alternatives(narrow);
  if (w == null || n == null) return false;
  return n.every((alt) => w.any((o) => sameNodes(alt, o)));
}
