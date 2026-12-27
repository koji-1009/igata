/// What reading a schema ignores of its `not`, its `if` / `then` / `else` and
/// its `unevaluated*`, and what of that is warned of, which is decided once,
/// where all is read and lowered ([IgnoredWarnings]).
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../refutation.dart';

/// The warning where `else` is read for every value.
const elseForEveryValue =
    'if / then / else: Dart has no type for the values if does not admit; '
    'else is read for every value';

/// The warning where an `if` / `then` / `else` is ignored.
const conditionalIgnored =
    'if / then / else is ignored: Dart has no type for a value that '
    'depends on another';

/// The warning where a `not` is ignored.
const notIgnored = 'not is ignored: Dart has no type for what it leaves out';

/// The warning where a `not` is ignored for one of the values it lists.
const notIgnoredForValue =
    'not is ignored for this value: Dart has no type that leaves it out';

/// What the reading of one schema ignores: kept with what the schema admits.
/// A `not` or `if` is known by a key: `not `, `else ` (an `else` read for
/// every value) or `if ` and the key of the schema that has it, or that key
/// alone, of an `if`.
final class Ignored {
  /// The schemas whose `if` / `then` / `else` is ignored alone
  /// (`Conditionals.of`) and what the schema they are in admits does not read
  /// (`Analyzer._decided`): its own, and those of the schemas its `allOf`
  /// lists in it, which read the same value. A schema it is in the `allOf` of
  /// reads them again.
  List<Node> ifs = const [];

  /// The schemas whose `not` or `if` / `then` / `else` is ignored in a side
  /// of an `if` that is read, in the schema or one it is read with. A schema
  /// it is read with may say more of them (`Analyzer._readWhole`).
  Map<String, Node> partly = const {};

  /// Whether the schema's own `if` / `then` / `else`, read by kind
  /// (`Analyzer._conditional`), is among [partly].
  bool ownIf = false;

  /// The schemas whose `not` no Dart type says alone and what the schema they
  /// are in admits does not apply either (`Analyzer._applyNot`): its own, and
  /// those of the schemas it is read with (its `allOf` members, the targets
  /// of its references). A schema it is read with applies them again.
  List<Node> nots = const [];

  /// Whether the schema's own `not` is ignored where it is read alone.
  bool ownNot = false;

  /// Where an `unevaluatedProperties` or `unevaluatedItems` is that decides
  /// each value the schema lists.
  List<String> decided = const [];

  /// The warnings of what is ignored (`true`), and of what is not after all,
  /// here or in a schema read before (`false`); `null` where there is none,
  /// as in most schemas.
  Map<Diagnostic, bool>? _warnings;

  /// Keeps that what [message] says at [at] is ignored.
  void warn(String at, String message) =>
      (_warnings ??= {})[Diagnostic(at, message)] = true;

  /// Keeps that what [warnings] say is not ignored after all: this schema
  /// says it.
  void apply(List<Diagnostic> warnings) {
    for (final d in warnings) {
      (_warnings ??= {})[d] = false;
    }
  }
}

/// Decides which of what schemas ignore is warned of.
final class IgnoredWarnings(
  /// Whether schemas admit values.
  final Acceptance acceptance,
) {
  /// The nots and `if`s in the values of types ([settle]), by their keys, and
  /// whether each type with one applies it.
  final Map<String, (Node, bool)> _settled = {};

  /// The warnings of the `not` or `if` of the schema at [c], known by [key].
  List<Diagnostic> of(String key, Node c) => key.startsWith('not ')
      ? [
          Diagnostic(c.child('not').at, notIgnored),
          for (final (_, at)
              in acceptance.notValues(c) ?? const <(Object?, Node)>[])
            Diagnostic(at.at, notIgnoredForValue),
        ]
      : [
          Diagnostic(
            c.child('if').at,
            key.startsWith('else ') ? elseForEveryValue : conditionalIgnored,
          ),
        ];

  /// Keeps whether a type has the `not` or `if` of the schema at [c], known by
  /// [key], [applied]: it is warned of where one ignores it.
  void settle(String key, Node c, {required bool applied}) {
    final (_, before) = _settled[key] ?? (c, true);
    _settled[key] = (c, before && applied);
  }

  /// Warns, in [diagnostics], of what the schemas read ignore, [read] in the
  /// order they were, but for what one read later applies and what each type
  /// with it does; and leaves out the warnings of each `unevaluated*` that
  /// decides the values listed.
  void warn(Iterable<Ignored> read, Diagnostics diagnostics) {
    final warnings = <Diagnostic>{};
    final decided = <String>{};
    for (final ignored in read) {
      decided.addAll(ignored.decided);
      ignored._warnings?.forEach(
        (d, still) => still ? warnings.add(d) : warnings.remove(d),
      );
    }
    for (final MapEntry(:key, value: (c, applied)) in _settled.entries) {
      if (applied) warnings.removeAll(of(key, c));
    }
    for (final d in warnings) {
      diagnostics.warn(d.at, d.message);
    }
    diagnostics.warnings.removeWhere(
      (d) => decided.contains(d.at) && d.message.startsWith('unevaluated'),
    );
  }
}
