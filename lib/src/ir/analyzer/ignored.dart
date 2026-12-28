/// What reading a schema ignores of its `not` and its `if` / `then` / `else`.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';

/// What reading one schema ignores. A schema it is read with may say more of
/// it. A `not` or `if` is known by a key: `not `, `else ` (an `else` read for
/// every value) or `if ` and the key of the schema that has it, or that key
/// alone, of an `if`.
final class const Ignored({
  /// The schemas whose `if` / `then` / `else` is ignored alone
  /// (`Conditionals.of`) and what the schema they are in admits does not read
  /// (`Analyzer._decided`): its own, and those of the schemas its `allOf`
  /// lists in it, which read the same value. A schema it is in the `allOf` of
  /// reads them again.
  final List<Node> ifs = const [],

  /// The schemas whose `not` or `if` / `then` / `else` is ignored in a side
  /// of an `if` that is read, in the schema or one it is read with, by key. A
  /// schema it is read with may say more of them (`Analyzer._readWhole`).
  final Map<String, Node> partly = const {},

  /// Whether the schema's own `if` / `then` / `else`, read by kind
  /// (`Analyzer._conditional`), is among [partly].
  final bool ownIf = false,

  /// The schemas whose `not` no Dart type says alone and what the schema they
  /// are in admits does not apply either (`Analyzer._applyNot`): its own, and
  /// those of the schemas it is read with (its `allOf` members, the targets
  /// of its references). A schema it is read with applies them again.
  final List<Node> nots = const [],

  /// What the schema's own `not` is warned of where it is ignored, read
  /// alone; none where it is not ignored.
  final List<Diagnostic> ownNot = const [],
}) {
  /// This with what is given in place.
  Ignored copyWith({
    List<Node>? ifs,
    Map<String, Node>? partly,
    bool? ownIf,
    List<Node>? nots,
    List<Diagnostic>? ownNot,
  }) => Ignored(
    ifs: ifs ?? this.ifs,
    partly: partly ?? this.partly,
    ownIf: ownIf ?? this.ownIf,
    nots: nots ?? this.nots,
    ownNot: ownNot ?? this.ownNot,
  );
}
