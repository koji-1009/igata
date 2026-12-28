/// What a schema says of arrays: their items by position and past it, and
/// their lengths; and what array facets say read from them alone.
library;

import '../../loader/document.dart';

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
  /// ([evaluated]): to the schemas it is met with, it evaluates every item.
  final List<Node>? unevaluated,

  /// `minItems`.
  final int? minItems,

  /// `maxItems`.
  final int? maxItems,
}) {
  /// Whether it evaluates every item, so that an `unevaluatedItems` met
  /// with it types none: `items` types those past [prefix], or there are
  /// none.
  bool get evaluatesAll => items.isNotEmpty || closed || evaluatesRest;

  /// Whether no array has a length it admits: `maxItems` below `minItems`,
  /// or `minItems` past the items a closed tuple has.
  bool get admitsNone {
    final min = minItems ?? 0;
    final max = maxItems;
    return (max != null && max < min) || (closed && min > prefix.length);
  }

  /// This facet, of a schema whose parts are met, as the schemas it is met
  /// with see it: its [unevaluated] types the items past those its parts
  /// evaluate, and it evaluates every item then.
  ArrayFacet get evaluated {
    final rest = evaluatesAll ? const <Node>[] : unevaluated!;
    final none = rest.any((s) => s.value == false);
    return ArrayFacet(
      items: none || rest.isEmpty ? items : rest,
      prefix: prefix,
      closed: closed || none,
      evaluatesRest: true,
      minItems: minItems,
      maxItems: maxItems,
    );
  }

  /// This facet with no item from the position [end] of its [prefix] on.
  ArrayFacet endedAt(int end) => ArrayFacet(
    prefix: prefix.sublist(0, end),
    closed: true,
    minItems: minItems,
    maxItems: maxItems,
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

/// Whether the items of [a] and [b] are those of the same schemas, by
/// location: of neither are items by position.
bool sameItems(ArrayFacet a, ArrayFacet b) =>
    a.prefix.isEmpty &&
    b.prefix.isEmpty &&
    a.items.isNotEmpty &&
    sameNodes(a.items, b.items);
