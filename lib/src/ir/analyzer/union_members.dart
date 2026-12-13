/// What the members of a `oneOf` / `anyOf` say before they are read: the
/// keys a member asks for alone, and the `discriminator` that tells them
/// apart. Read from the document alone.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../refutation.dart';
import '../semantics_ir.dart';
import 'keywords.dart';
import 'references.dart';

/// Reads the members of unions from the document.
final class UnionMembers(
  /// The document.
  final Document document,

  /// What schemas do not admit.
  final Refuter refuter,

  /// Where references reach.
  final References references,
) {
  OasVersion get _version => document.version;

  /// The keys the `oneOf` member at [node] asks for, where that is all it
  /// asks ([Variant.keys]): of every value ([_keysOnly], with the properties
  /// [declared] beside the `oneOf`), or, in 3.1 and 3.2, of the values of
  /// the one `$ref` or `$dynamicRef` beside them, with annotations at most
  /// (`{$ref: Lookup, required: [id]}`).
  MemberKeys? keys(Node node, Map<String, Object?>? declared) {
    final keys = _keysOnly(node, const {}, declared);
    if (keys != null) return MemberKeys(keys);
    final m = node.map;
    final targets = references.targets(node);
    if (m == null || !_version.isJsonSchema || targets.length != 1) {
      return null;
    }
    final asksKeys = m.keys.every(
      (k) =>
          k == r'$ref' ||
          k == r'$dynamicRef' ||
          k == 'required' ||
          _saysNothing(m, k),
    );
    if (!asksKeys) return null;
    final required = m['required'];
    return MemberKeys(
      {
        if (required is List<Object?>)
          for (final key in required)
            if (key is String) key,
      }.toList(),
      beside: targets.single.key,
    );
  }

  /// The keys the schema at [node] requires, when that is all it asks of
  /// an object: `required` (none for an empty one), `type: object` and
  /// properties that admit any value or restate the property [declared]
  /// beside the `oneOf`, with annotations and keywords for strings, numbers
  /// and arrays, an object with one of them at least; a `$ref` or
  /// `$dynamicRef`, with annotations at most (anything next to a 3.0
  /// `$ref`), to such a schema; or in 3.1 and 3.2, such keywords next to
  /// references to such schemas, which require their keys too. A schema
  /// reached again on the way ([seen]) is none.
  List<String>? _keysOnly(
    Node node,
    Set<String> seen, [
    Map<String, Object?>? declared,
  ]) {
    final m = node.map;
    if (m == null || seen.contains(node.key)) return null;
    final path = {...seen, node.key};
    final targets = references.targets(node);
    List<String>? reached() {
      final keys = <String>[];
      for (final target in targets) {
        final more = _keysOnly(target, path);
        if (more == null) return null;
        keys.addAll(more);
      }
      return keys;
    }

    // In 3.0 the keywords next to $ref are ignored.
    if (targets.isNotEmpty && !_version.isJsonSchema) return reached();
    final propertiesNode = node.child('properties');
    final otherKinds = {
      ...stringKeywords,
      ...numberKeywords,
      ...arrayAsking(_version),
    };
    final allowed = m.entries.every((e) {
      final k = e.key;
      final x = e.value;
      return k == r'$ref' ||
          k == r'$dynamicRef' ||
          k == 'required' ||
          _saysNothing(m, k) ||
          otherKinds.contains(k) ||
          (k == 'type' && x == 'object') ||
          (k == 'properties' &&
              x is Map<String, Object?> &&
              x.keys.every(
                (key) =>
                    _admitsAnyValue(propertiesNode.child(key), const {}) ||
                    _restates(x[key], declared?[key]),
              ));
    });
    final keys = allowed ? reached() : null;
    // Annotations alone admit every value, not only objects.
    final object =
        targets.isNotEmpty ||
        m.containsKey('required') ||
        m.containsKey('type') ||
        m.containsKey('properties');
    if (keys == null || !object) return null;
    final required = m['required'];
    return {
      ...keys,
      if (required is List<Object?>)
        for (final key in required)
          if (key is String) key,
    }.toList();
  }

  /// Whether the schema at [node] admits every value: `true`, annotations
  /// alone, or a `$ref` or `$dynamicRef` to such a schema next to them (next
  /// to anything, for a 3.0 `$ref`).
  bool _admitsAnyValue(Node node, Set<String> seen) {
    if (node.value == true) return true;
    final m = node.map;
    if (m == null || seen.contains(node.key)) return false;
    final readsSiblings = m[r'$ref'] is! String || _version.isJsonSchema;
    if (readsSiblings &&
        !m.keys.every(
          (k) => k == r'$ref' || k == r'$dynamicRef' || _saysNothing(m, k),
        )) {
      return false;
    }
    final path = {...seen, node.key};
    return references.targets(node).every((t) => _admitsAnyValue(t, path));
  }

  /// Whether keyword [k] of the schema [m] says nothing for [_keysOnly]: an
  /// annotation in kanagata's narrow sense, no keyword of a 3.0 Schema
  /// Object, or an `if`, `then` or `else` alone ([Refuter.lone]).
  bool _saysNothing(Map<String, Object?> m, String k) =>
      isPlainAnnotation(k) || !refuter.defines(k) || Refuter.lone(m, k);

  /// Whether a property schema of a `oneOf` member asks nothing its
  /// declaration beside the `oneOf` ([declared]) does not: the same
  /// keywords with equal values, annotations aside.
  bool _restates(Object? schema, Object? declared) {
    if (schema is! Map<String, Object?> || declared is! Map<String, Object?>) {
      return false;
    }
    bool within(Map<String, Object?> a, Map<String, Object?> b) => a.keys
        .where((k) => !_saysNothing(a, k))
        .every((k) => b.containsKey(k) && jsonEquals(a[k], b[k]));
    return within(schema, declared) && within(declared, schema);
  }

  /// The `discriminator` of the schema [m] at [node], which OpenAPI requires
  /// to be an object with a string `propertyName` and a `mapping` of
  /// strings, each reaching a schema: an error where it is not.
  Discriminator? discriminator(Node node, Map<String, Object?> m) {
    if (!m.containsKey('discriminator')) return null;
    final at = node.child('discriminator');
    final d = m['discriminator'];
    if (d is! Map<String, Object?>) {
      throw GenerateError(at.at, 'discriminator must be an object');
    }
    if (!d.containsKey('propertyName')) {
      throw GenerateError(at.at, 'a discriminator must have a propertyName');
    }
    final name = d['propertyName'];
    if (name is! String) {
      throw GenerateError(
        at.child('propertyName').at,
        'propertyName must be a string',
      );
    }
    // A plain name is a component's; anything else a URI reference.
    Node resolve(Node node, String target) => document.resolve(
      node,
      RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(target)
          ? '#/components/schemas/$target'
          : target,
    );
    final mapping = <String, Node>{};
    if (d.containsKey('mapping')) {
      final mappingNode = at.child('mapping');
      final raw = d['mapping'];
      if (raw is! Map<String, Object?>) {
        throw GenerateError(mappingNode.at, 'mapping must be an object');
      }
      for (final entry in raw.entries) {
        final target = entry.value;
        final entryNode = mappingNode.child(entry.key);
        if (target is! String) {
          throw GenerateError(entryNode.at, 'a mapping value must be a string');
        }
        mapping[entry.key] = resolve(entryNode, target);
      }
    }
    Node? defaultMapping;
    if (_version == OasVersion.v32 && d.containsKey('defaultMapping')) {
      final defaultNode = at.child('defaultMapping');
      final target = d['defaultMapping'];
      if (target is! String) {
        throw GenerateError(defaultNode.at, 'defaultMapping must be a string');
      }
      defaultMapping = resolve(defaultNode, target);
    }
    return Discriminator(name, mapping, at.at, defaultMapping);
  }
}
