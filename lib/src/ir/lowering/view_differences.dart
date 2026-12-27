/// Which schemas are declared twice: what the API sends and what is sent
/// to it differ, by a `readOnly` / `writeOnly` property.
library;

import '../../loader/document.dart';
import '../analyzer.dart';
import '../semantics_ir.dart';
import 'object_keys.dart';
import 'view.dart';

/// Tells which schemas differ by view.
final class ViewDifferences(
  /// The analyzer.
  final Analyzer analyzer,

  /// The keys of objects.
  final ObjectKeys keys,
) {
  final Map<String, bool> _differs = {};
  final Map<String, (bool, Set<String>)> _scans = {};
  final Map<String, Node> _nodeOf = {};

  /// Another, which knows what this knows of which schemas differ, and
  /// nothing more of them.
  ViewDifferences copy() =>
      ViewDifferences(analyzer, keys).._differs.addAll(_differs);

  /// Records [node], a schema reached by its key.
  void see(Node node) => _nodeOf[_keyOf(node)] = node;

  /// The key of the schema at [node], read in its own resource: a schema may
  /// differ by view where a `$dynamicRef` in it reaches one that does.
  String _keyOf(Node node) => analyzer.cacheKey(analyzer.document.enter(node));

  /// Whether the schema at [node] is declared twice: what the API sends and
  /// what is sent to it differ, by a `readOnly` / `writeOnly` property in
  /// it or a schema it refers to.
  bool differs(Node node) {
    final asked = _keyOf(node);
    final known = _differs[asked];
    if (known != null) return known;
    // Every named schema reachable from here, and what each refers to.
    final reach = <String, (bool, Set<String>)>{};
    final queue = [(asked, node)];
    while (queue.isNotEmpty) {
      final (at, n) = queue.removeLast();
      if (reach.containsKey(at) || _differs.containsKey(at)) continue;
      final scan = _scanNode(at, n);
      reach[at] = scan;
      for (final key in scan.$2) {
        if (!reach.containsKey(key) && !_differs.containsKey(key)) {
          queue.add((key, _nodeOf[key]!));
        }
      }
    }
    final result = {
      for (final entry in reach.entries) entry.key: entry.value.$1,
    };
    bool of(String key) => result[key] ?? _differs[key] ?? false;
    var changed = true;
    while (changed) {
      changed = false;
      for (final entry in reach.entries) {
        if (result[entry.key]!) continue;
        if (entry.value.$2.any(of)) {
          result[entry.key] = true;
          changed = true;
        }
      }
    }
    _differs.addAll(result);
    return _differs[asked]!;
  }

  /// Whether the schema at [node], [at] its key, has a `readOnly` /
  /// `writeOnly` property itself, and the schemas it refers to; of what
  /// admits no value, neither.
  (bool, Set<String>) _scanNode(String at, Node node) =>
      _scans.putIfAbsent(at, () {
        final refs = <String>{};
        var direct = false;
        // Schemas met into one inside themselves are scanned once.
        final scanned = Set<Info>.identity();
        final scannedMeets = <String>{};
        void scan(Info info, {bool top = false}) {
          // What admits no value is `Never` in either view.
          if (info.isNever) return;
          final alias = info.alias;
          if (alias != null && !top) {
            refs.add(_keyOf(alias));
            see(alias);
            return;
          }
          final meets = info.meets?.key;
          if (meets == null ? !scanned.add(info) : !scannedMeets.add(meets)) {
            return;
          }
          final object = info.object;
          if (object != null) {
            for (final key in object.properties.keys) {
              final p = analyzer.valueAt(object, key);
              if (keys.omits(object, key, p, View.read) ||
                  keys.omits(object, key, p, View.write)) {
                direct = true;
              }
              scan(p);
            }
            if (keys.othersTyped(object)) {
              for (final s in object.additional ?? const <Node>[]) {
                scan(analyzer.analyze(s));
              }
              for (final (_, s) in object.patterns) {
                scan(analyzer.analyze(s));
              }
            }
          }
          final array = info.array;
          if (array != null) {
            for (final s in array.items) {
              scan(analyzer.analyze(s));
            }
            for (final item in array.prefix) {
              for (final s in item) {
                scan(analyzer.analyze(s));
              }
            }
          }
          final union = info.union;
          if (union != null) {
            for (final v in union.variants) {
              scan(v.info);
            }
          }
        }

        scan(analyzer.analyze(node), top: true);
        return (direct, refs);
      });
}
