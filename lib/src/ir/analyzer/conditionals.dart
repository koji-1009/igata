/// `if` / `then` / `else` where a Dart type says it: how a schema reads it
/// ([Conditional]), and the parts every value of a kind matches. Read from
/// the document alone, before the schemas are.
library;

import '../../loader/document.dart';
import '../refutation.dart';
import '../semantics_ir.dart';
import '../value_sets.dart';

/// The warning where `else` is read for every value.
const elseForEveryValue =
    'if / then / else: Dart has no type for the values if does not admit; '
    'else is read for every value';

/// The warning where an `if` / `then` / `else` is ignored.
const conditionalIgnored =
    'if / then / else is ignored: Dart has no type for a value that '
    'depends on another';

/// How schemas read their `if` / `then` / `else`.
final class Conditionals(
  /// What schemas do not admit.
  final Refuter refuter,
) {
  /// The document.
  Document get document => refuter.document;

  /// How the schemas read their `if` / `then` / `else`, by location
  /// ([of]).
  final Map<String, Conditional?> _reads = {};

  /// Whether the schema [m] has an `if` / `then` / `else` that asks
  /// something: `if` and `then` or `else`, in 3.1 and 3.2.
  bool asks(Map<String, Object?> m) =>
      document.version.isJsonSchema &&
      m.containsKey('if') &&
      (m.containsKey('then') || m.containsKey('else'));

  /// How the schema [m] at [node] reads its `if` / `then` / `else`: the
  /// value is as `then` says where `if` admits it, and as `else` says where
  /// it does not, where a Dart type says the values `if` does not admit
  /// ([Refuter.refuted]) of the kinds the schema and `else` are
  /// (`Analyzer.restrict`); else `else` is read for every value. Where both
  /// parts can be objects, or both arrays, Dart has no type for them apart
  /// (no union of the shapes of one kind made from them); there, and where
  /// `if` and `then` are all there is and the values `if` does not admit are
  /// not said, it is ignored (`null`; [warn]). Read from the kinds the
  /// schema, `if`, `then` and `else` admit at most ([Listing.kindsAtMost]),
  /// before they are read.
  Conditional? of(Node node, Map<String, Object?> m) {
    if (!asks(m)) return null;
    final here = document.enter(node);
    final key = document.scopedKey(here);
    if (_reads.containsKey(key)) return _reads[key];
    final hasElse = m.containsKey('else') && m['else'] != true;
    final listing = refuter.listing;
    final kinds = listing.kindsAtMost(here);
    final otherwise =
        kinds & (hasElse ? listing.kindsAtMost(here.child('else')) : Kind.all);
    // An if that asks nothing of the kinds the schema is admits every value.
    var refuted = kinds & ~refuter.wholeKinds(here.child('if')) == 0
        ? ValueSet()
        : refuter.refuted(here.child('if'), [here]);
    if (refuted != null && !_restrictable(otherwise, refuted)) refuted = null;
    Conditional? read;
    if (refuted != null || hasElse) {
      final first =
          kinds &
          listing.kindsAtMost(here.child('if')) &
          (m.containsKey('then')
              ? listing.kindsAtMost(here.child('then'))
              : Kind.all);
      final second = otherwise & (refuted?.kindsOf ?? Kind.all);
      if (first & second & (Kind.object | Kind.array) == 0) {
        read = Conditional(
          refuted,
          first,
          second,
          everyValue: refuted == null && otherwise != 0,
        );
      }
    }
    return _reads[key] = read;
  }

  /// Warns where the `if` / `then` / `else` of the schema [m] at [node] is
  /// ignored, and where its `else` is read for every value: values `if`
  /// admits that `then` does not and `else` does are typed too ([of]).
  void warn(Node node, Map<String, Object?> m) {
    if (!asks(m)) return;
    final read = of(node, m);
    if (read == null) {
      document.diagnostics.warn(
        node.child('if').at,
        conditionalIgnored,
        by: node.key,
      );
    } else if (read.everyValue) {
      document.diagnostics.warn(
        node.child('if').at,
        elseForEveryValue,
        by: node.key,
      );
    }
  }

  /// The parts of the `if` / `then` / `else` of the schema [m] at [here]
  /// that every value of [kind] it admits matches, where a Dart type says
  /// it ([of]): `if` and `then` where only values `if` admits can be of the
  /// kind, `else` where only the others can. They evaluate for an
  /// `unevaluatedProperties` / `unevaluatedItems` wherever a value of the
  /// kind is.
  List<Node> parts(Node here, Map<String, Object?> m, int kind) {
    final read = of(here, m);
    if (read == null) return const [];
    return [
      if (read.first & kind != 0) ...[
        here.child('if'),
        if (m.containsKey('then')) here.child('then'),
      ],
      if (read.second & kind != 0 && m.containsKey('else')) here.child('else'),
    ];
  }
}

/// How a schema reads its `if` / `then` / `else` ([Conditionals.of]):
/// `else` for the values `if` does not admit, where a Dart type says them
/// ([refuted]), else for every value; and the kinds each part can be at
/// most, where `if` admits the value ([first]) and where it does not
/// ([second]).
final class const Conditional(
  /// The values `if` does not admit, where a Dart type says them.
  final ValueSet? refuted,

  /// The kinds the part `if` admits the value of can be at most.
  final int first,

  /// The kinds the other part can be at most.
  final int second, {

  /// Whether `else` is read for every value where some value is of a kind
  /// it admits: values `if` admits that `then` does not are typed too.
  required final bool everyValue,
});

/// Whether `Analyzer.restrict` says the values of [set] of a schema of
/// [kinds] at most: not where it leaves the integers out of the numbers, nor
/// where it lists values beside every value of another kind.
bool _restrictable(int kinds, ValueSet set) {
  if (set.isAll || set.isEmpty) return true;
  final listed = set.values.any((v) => Kind.of(v) & kinds != 0);
  if (listed &&
      (kinds & set.kinds != 0 ||
          (set.arrays != null && kinds & Kind.array != 0) ||
          (set.objects != null && kinds & Kind.object != 0))) {
    return false;
  }
  return kinds & Kind.number != Kind.number ||
      kinds & set.kinds & Kind.number != Kind.fraction;
}
