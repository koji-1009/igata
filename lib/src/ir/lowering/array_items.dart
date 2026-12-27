/// The items of the arrays a schema admits, as their Dart types say them:
/// at each position, within what `contains` leaves, and where an item
/// matching a `contains` is.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../analyzer.dart';
import '../semantics_ir.dart';

/// The warning of the `contains` at [at] with a `maxContains` of 0, where no
/// Dart type says the items it does not admit.
void _warnNone(Diagnostics diagnostics, String at) => diagnostics.warn(
  at,
  'contains is ignored: Dart has no type for the items it does not admit',
);

/// Reads the items of arrays.
final class ArrayItems(
  /// The analyzer.
  final Analyzer analyzer,
) {
  /// Warns of the `contains` of the arrays of [info] no Dart type says, but
  /// those that say no more than a length (`Contains.lengthOnly`) and those an
  /// `unevaluatedItems` around them leaves owed nothing, and those decided for
  /// each value it lists; of a union, of those
  /// of its variants too, which a typedef of it met with them does not lower.
  void warnUnsaid(Info info) {
    if (info.union case final union?) {
      for (final v in union.variants) {
        warnUnsaid(v.info);
      }
    }
    if (info.array case final array?
        when info.effectiveKinds & Kind.array != 0) {
      for (final keyword in array.unsaid) {
        if (array.said.contains(keyword.key)) continue;
        // Of the arrays it lists, those it rejects are left out.
        if (info.literals?.every(
              (v) => analyzer.contains.admits(keyword, v) != null,
            ) ??
            false) {
          continue;
        }
        if (_lengthOnly(info, array, keyword)) continue;
        _warnKeyword(keyword);
      }
    }
  }

  /// The warning of a `contains` or `maxContains` [keyword] no Dart type
  /// says (see [ArrayFacet.unsaid]).
  void _warnKeyword(Node keyword) {
    final diagnostics = analyzer.document.diagnostics;
    if (analyzer.contains.noneOf(keyword) case final contains?) {
      _warnNone(diagnostics, contains.at);
    } else if (keyword.pointer.endsWith('/maxContains')) {
      diagnostics.warn(
        keyword.at,
        'maxContains is ignored: a Dart list does not say how many items '
        'match',
      );
    } else {
      diagnostics.warn(
        keyword.at,
        'contains is ignored: a Dart list does not say which items match',
      );
    }
  }

  /// Whether [keyword] says no more of [array], [info]'s, than a length
  /// (`Contains.lengthOnly`), where a position that admits no value ends it, as
  /// it ends its type.
  bool _lengthOnly(Info info, ArrayFacet array, Node keyword) => analyzer
      .contains
      .lengthOnly(analyzer.endedArray(info.node, array), keyword);

  /// Warns of the `contains` of the arrays of [info] that [matchedOne] warns
  /// of, where [info] is of a reference's type, which does not lower them: of
  /// a union, of those of its variants too.
  void warnMatched(Info info) {
    for (final v in info.union?.variants ?? const <Variant>[]) {
      warnMatched(v.info);
    }
    if (info.array case final array?
        when info.literals == null && info.effectiveKinds & Kind.array != 0) {
      matchedOne(info, array);
    }
  }

  /// The item at [index] of [info]'s arrays ([array]), of [schemas]: the
  /// items past the prefix where [index] is `null`. Within what its
  /// `maxContains: 0` leaves, where a Dart type says it, else with a
  /// warning. With the keys that schemas not read declare inside it.
  Info item(Info info, ArrayFacet array, List<Node> schemas, int? index) {
    var item = analyzer.meetNodes(
      schemas.isEmpty ? info.node : schemas.first,
      schemas,
    );
    for (final within in array.within) {
      if (index != null && index < within.from) continue;
      final left = analyzer.restrict(item, within.values);
      if (left == null) {
        _warnNone(analyzer.document.diagnostics, within.at);
        continue;
      }
      if (identical(left, item)) continue;
      // The same restriction of the same schema is one schema, reached
      // again inside itself.
      item = left.copyWith(
        meets: analyzer.madeOf([
          item,
        ], (of) => '${of.single} without ${within.at}'),
      );
    }
    return analyzer.declaringInside(
      analyzer.anyOfItem(info.node, array, item, index),
      saidOfItem(array.conditional, array, index),
    );
  }

  /// [array], [info]'s, where an item at least matches each of its
  /// `contains`: the tuple of the one place such an item can be at, where
  /// its tuple is closed and there is one; `null` where there is none, which
  /// no array is. Where it is at one of several, which no Dart type says,
  /// that `contains` is ignored, with a warning where it says more than a
  /// length (`Contains.lengthOnly`).
  ArrayFacet? matchedOne(Info info, ArrayFacet array) {
    var current = ArrayFacet(
      items: array.items,
      prefix: array.prefix,
      closed: array.closed,
      anyOf: array.anyOf,
      minItems: array.minItems,
      maxItems: array.maxItems,
      within: array.within,
      matchless: array.matchless,
      conditional: array.conditional,
    );
    for (final c in array.contains) {
      final next = _oneMatch(info, current, c);
      if (next == null) return null;
      if (identical(next, current)) {
        if (!_lengthOnly(info, current, c)) {
          _warnKeyword(c);
        }
        continue;
      }
      current = next;
    }
    return current;
  }

  /// [array] with an item matching [contains] at the one place it can be
  /// at: [array] itself where it can be at several, `null` where at none.
  ArrayFacet? _oneMatch(Info info, ArrayFacet array, Node contains) {
    final p = array.prefix.length;
    final max = array.maxItems;
    // The most items of the closed tuple: a list with a `contains` here has
    // a bound (`Contains.facet`), which meets and evaluations keep.
    final n = array.closed && (max == null || p < max) ? p : max!;
    final min = array.minItems ?? 0;
    final from = min > 1 ? min : 1;
    if (n < from) return null;
    final matched = analyzer.analyze(contains);
    bool admits(List<Node> schemas, int i) => !analyzer.meet(contains, [
      item(info, array, schemas, i),
      matched,
    ]).isNever;
    final inPrefix = n < p ? n : p;
    final places = [
      for (var i = 0; i < inPrefix; i++) admits(array.prefix[i], i),
    ];
    final rest = n > p && admits(array.items, p);
    final first = places.indexOf(true);
    final f = first >= 0 ? first : (rest ? p : -1);
    if (f < 0) return null;
    final count = places.where((x) => x).length + (rest ? n - p : 0);
    final length = from > f + 1 ? from : f + 1;
    if (n != length || count != 1) return array;
    if (p == 0) {
      // Of one item, of items alike: a list of them.
      return ArrayFacet(
        items: [...array.items, contains],
        anyOf: array.anyOf,
        minItems: 1,
        maxItems: 1,
        within: array.within,
        conditional: array.conditional,
      );
    }
    return ArrayFacet(
      prefix: [
        for (var i = 0; i < n; i++)
          [...(i < p ? array.prefix[i] : array.items), if (i == f) contains],
      ],
      closed: true,
      anyOf: array.anyOf,
      minItems: n,
      maxItems: n,
      within: array.within,
      conditional: array.conditional,
    );
  }
}
