import 'loader/nodes.dart';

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

  /// The schemas whose type each of [warnings] is so of, by
  /// [Node.scopedKey]: one is taken back where it is so of none ([retract]).
  /// `null` is of no schema's type: it stays.
  final Map<Diagnostic, Map<String, Node?>> _by = {};

  /// While [undone] runs: how to take back each change, in order.
  List<void Function()>? _undo;

  /// While [undone] runs: how to make each change again, in order
  /// (`Analyzer.analyze`).
  List<void Function()>? made;

  /// Puts [warnings] and [infos] in the order of where they are, whenever
  /// they were added: the document's, those in `components.schemas` first,
  /// then those in other files, file by file by their paths. In a file they
  /// are in the order [placeOf] gives for [comparePlaces], and those at one
  /// place in that of what they say.
  void order(List<int> Function(String at) placeOf) {
    for (final list in [warnings, infos]) {
      final placed = [
        for (final d in list)
          (
            diagnostic: d,
            file: d.at.substring(0, d.at.indexOf('#')),
            place: [
              d.at.startsWith('#/components/schemas') ? 0 : 1,
              ...placeOf(d.at),
            ],
          ),
      ];
      placed.sort((a, b) {
        var c = a.file.compareTo(b.file);
        if (c == 0) c = comparePlaces(a.place, b.place);
        return c != 0
            ? c
            : a.diagnostic.message.compareTo(b.diagnostic.message);
      });
      list.setAll(0, [for (final p in placed) p.diagnostic]);
    }
  }

  /// Adds a warning once, which is so of the type of the schema [by], where
  /// that may be taken back ([retract]).
  void warn(String at, String message, {Node? by}) {
    made?.add(() => warn(at, message, by: by));
    final d = Diagnostic(at, message);
    final all = _by[d] ??= {};
    final key = by?.scopedKey ?? '';
    if (all.containsKey(key)) return;
    all[key] = by;
    if (all.length == 1) warnings.add(d);
    _undo?.add(() => _notSo(d, [key]));
  }

  /// Takes back a warning added before of the schemas that [of] tells, where
  /// what it said is not so of them after all: the schema around the part it
  /// is of says it. It stays where it is so of another.
  void retract(String at, String message, bool Function(Node by) of) {
    made?.add(() => retract(at, message, of));
    final d = Diagnostic(at, message);
    final all = _by[d];
    if (all == null) return;
    final not = {
      for (final MapEntry(:key, value: by) in all.entries)
        if (by != null && of(by)) key: by,
    };
    if (not.isEmpty) return;
    _notSo(d, not.keys);
    _undo?.add(() {
      if (all.isEmpty) warnings.add(d);
      all.addAll(not);
    });
  }

  /// Takes [d] back of the schemas by the keys [not].
  void _notSo(Diagnostic d, Iterable<String> not) {
    final all = _by[d]!;
    not.forEach(all.remove);
    if (all.isEmpty) warnings.remove(d);
  }

  /// Adds a note once.
  void info(String at, String message) {
    made?.add(() => info(at, message));
    final key = Diagnostic('$at\u0000info', message);
    if (!_seen.add(key)) return;
    final d = Diagnostic(at, message);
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

  /// [body]'s result, with the diagnostics it adds and takes back undone,
  /// but where [keepIf] keeps them: what it reads is said where it is read
  /// again.
  T undone<T>(T Function() body, {required bool Function(T result) keepIf}) {
    final outer = _undo;
    final outerMade = made;
    final undo = _undo = [];
    final changes = made = [];
    var keep = false;
    try {
      final result = body();
      keep = keepIf(result);
      return result;
    } finally {
      _undo = outer;
      made = outerMade;
      if (keep) {
        outer?.addAll(undo);
        outerMade?.addAll(changes);
      } else {
        for (final u in undo.reversed) {
          u();
        }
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
