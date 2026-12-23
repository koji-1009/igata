/// A warning or note about the document, at a location.
final class const Diagnostic(
  /// Where: `#/components/schemas/User`, `schemas/User.yaml#/properties/id`
  /// or `3:5` (a file's line and column).
  final String at,

  /// What.
  final String message,
) {
  @override
  String toString() => '$at: $message';

  @override
  bool operator ==(Object other) =>
      other is Diagnostic && other.at == at && other.message == message;

  @override
  int get hashCode => Object.hash(at, message);
}

/// A document igata cannot generate from: a syntax error, a missing or
/// unresolvable reference, an unsupported version, a field OpenAPI requires.
final class const GenerateError(
  /// Where, as in [Diagnostic.at].
  final String at,

  /// What.
  final String message,
) implements Exception {
  @override
  String toString() => '$at: $message';
}

/// Collects diagnostics while generating.
final class Diagnostics {
  /// Warnings: parts of the document whose meaning the output does not say.
  final List<Diagnostic> warnings = [];

  /// Notes: parts typed wider than they say, which need no change.
  final List<Diagnostic> infos = [];

  final Set<Diagnostic> _seen = {};

  /// While [undone] runs: how to take back each change, in order.
  List<void Function()>? _undo;

  /// While [undone] runs: how to make each change again, in order
  /// (`Analyzer.analyze`).
  List<void Function()>? made;

  /// The declaration being read or written, by its place among them: the
  /// diagnostics added then are of it ([order]).
  int declaration = 0;

  /// The turn of each diagnostic ([turn]).
  final Expando<(int, int)> _turns = Expando();

  int _taken = 0;

  /// The turn of a diagnostic added now: it is of [declaration], and after
  /// those whose turn was taken before. One added later may take it ([warn]).
  (int, int) turn() => (declaration, _taken++);

  /// Puts [warnings] and [infos] in the order of the declarations they are
  /// of: those of each of the first [schemas] (the named schemas') in
  /// document order, by where [placeOf] says they are (see
  /// `Document.placeOf`), the others in the order of their turns (the
  /// operations', in their order).
  void order(List<int> Function(String at) placeOf, int schemas) {
    void sort(List<Diagnostic> list) {
      final placed = [
        for (final (i, d) in list.indexed)
          (
            diagnostic: d,
            of: _turns[d]!.$1,
            place: _turns[d]!.$1 < schemas ? placeOf(d.at) : const <int>[],
            // Those of one turn are in the order they were added.
            turn: [_turns[d]!.$2, i],
          ),
      ];
      placed.sort((a, b) {
        final c = a.of.compareTo(b.of);
        if (c != 0) return c;
        final p = comparePlaces(a.place, b.place);
        return p != 0 ? p : comparePlaces(a.turn, b.turn);
      });
      list
        ..clear()
        ..addAll([for (final p in placed) p.diagnostic]);
    }

    sort(warnings);
    sort(infos);
  }

  /// Keeps how to make [change] again ([made]).
  void _make(
    void Function(String at, String message) change,
    String at,
    String message,
  ) => made?.add(() => change(at, message));

  /// Adds a warning once, in its turn: [turn], where that was taken for it.
  void warn(String at, String message, {(int, int)? turn}) {
    _make(warn, at, message);
    final d = Diagnostic(at, message);
    if (!_seen.add(d)) return;
    _turns[d] = turn ?? this.turn();
    warnings.add(d);
    _undo?.add(() {
      _seen.remove(d);
      warnings.remove(d);
    });
  }

  /// Takes back a warning added before, where what it said is not so after
  /// all: the schema around the part it is of says it.
  void retract(String at, String message) {
    _make(retract, at, message);
    final i = warnings.indexOf(Diagnostic(at, message));
    final d = warnings.removeAt(i);
    _seen.remove(d);
    _undo?.add(() {
      _seen.add(d);
      warnings.insert(i, d);
    });
  }

  /// Adds a note once.
  void info(String at, String message) {
    _make(info, at, message);
    final key = Diagnostic('$at\u0000info', message);
    if (!_seen.add(key)) return;
    final d = Diagnostic(at, message);
    _turns[d] = turn();
    infos.add(d);
    _undo?.add(() {
      _seen.remove(key);
      infos.remove(d);
    });
  }

  /// The notes with [message] at one of [places] added since there were
  /// [from], taken back and added once at [at]: what they are of is one
  /// thing there.
  void gather(int from, String message, Set<String> places, String at) {
    final moved = <(int, Diagnostic)>[];
    for (var i = infos.length - 1; i >= from; i--) {
      final d = infos[i];
      if (d.message == message && places.contains(d.at)) moved.add((i, d));
    }
    if (moved.isEmpty) return;
    for (final (i, d) in moved) {
      infos.removeAt(i);
      _seen.remove(Diagnostic('${d.at}\u0000info', message));
    }
    _undo?.add(() {
      for (final (i, d) in moved.reversed) {
        infos.insert(i, d);
        _seen.add(Diagnostic('${d.at}\u0000info', message));
      }
    });
    info(at, message);
  }

  /// [body]'s result, with the diagnostics it adds and takes back undone:
  /// what it reads is said where it is read again.
  T undone<T>(T Function() body) {
    final outer = _undo;
    final outerMade = made;
    final undo = _undo = [];
    made = [];
    try {
      return body();
    } finally {
      _undo = outer;
      made = outerMade;
      for (final u in undo.reversed) {
        u();
      }
    }
  }
}

/// [a] and [b], places in the document (`Document.placeOf`), in document
/// order: a location before those in it.
int comparePlaces(List<int> a, List<int> b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    final c = a[i].compareTo(b[i]);
    if (c != 0) return c;
  }
  return a.length.compareTo(b.length);
}
