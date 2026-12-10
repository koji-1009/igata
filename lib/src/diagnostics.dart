/// A warning or note about the document, at a location.
final class Diagnostic {
  /// Creates a diagnostic.
  const Diagnostic(this.at, this.message);

  /// Where: `#/components/schemas/User`, `schemas/User.yaml#/properties/id`
  /// or `3:5` (a file's line and column).
  final String at;

  /// What.
  final String message;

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
final class GenerateError implements Exception {
  /// Creates the error.
  const GenerateError(this.at, this.message);

  /// Where, as in [Diagnostic.at].
  final String at;

  /// What.
  final String message;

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

  /// The declaration being read or written, by its place among them: the
  /// diagnostics added then are of it ([order]).
  int declaration = 0;

  /// The declaration each diagnostic is of ([declaration]).
  final Expando<int> _declarations = Expando();

  /// Puts [warnings] and [infos] in the order of the declarations they are
  /// of: those of each of the first [schemas] (the named schemas') in
  /// document order, by where [placeOf] says they are (see
  /// `Document.placeOf`), the others in the order they were added (the
  /// operations', in their order).
  void order(List<int> Function(String at) placeOf, int schemas) {
    void sort(List<Diagnostic> list) {
      final indexed = [
        for (var i = 0; i < list.length; i++)
          (
            list[i],
            i,
            (_declarations[list[i]] ?? 0) < schemas
                ? placeOf(list[i].at)
                : const <int>[],
          ),
      ];
      indexed.sort((a, b) {
        final c = (_declarations[a.$1] ?? 0).compareTo(
          _declarations[b.$1] ?? 0,
        );
        if (c != 0) return c;
        final p = comparePlaces(a.$3, b.$3);
        return p != 0 ? p : a.$2.compareTo(b.$2);
      });
      list
        ..clear()
        ..addAll([for (final (d, _, _) in indexed) d]);
    }

    sort(warnings);
    sort(infos);
  }

  /// Adds a warning once.
  void warn(String at, String message) {
    final d = Diagnostic(at, message);
    if (!_seen.add(d)) return;
    _declarations[d] = declaration;
    warnings.add(d);
    _undo?.add(() {
      _seen.remove(d);
      warnings.remove(d);
    });
  }

  /// Takes back a warning added before, where what it said is not so after
  /// all: the schema around the part it is of says it.
  void retract(String at, String message) {
    final d = Diagnostic(at, message);
    _seen.remove(d);
    final i = warnings.indexOf(d);
    warnings.removeAt(i);
    _undo?.add(() {
      _seen.add(d);
      warnings.insert(i, d);
    });
  }

  /// Adds a note once.
  void info(String at, String message) {
    final key = Diagnostic('$at\u0000info', message);
    if (!_seen.add(key)) return;
    final d = Diagnostic(at, message);
    _declarations[d] = declaration;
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
    final undo = _undo = [];
    try {
      return body();
    } finally {
      _undo = outer;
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
