/// The schema resources (`$id`) and anchors (`$anchor`, `$dynamicAnchor`)
/// of the files read, by absolute URI, and the keys that tell a document's
/// schemas from its data and its names.
library;

import 'document_text.dart';
import 'nodes.dart';
import 'pointer.dart';

/// Keywords whose values are data, not schemas: their `$id`s name nothing.
const dataKeywords = {'default', 'example', 'examples', 'const', 'enum'};

/// Keywords and fields whose values map names to schemas or other objects,
/// so their keys are names.
const nameKeywords = {
  'dependentSchemas',
  'properties',
  'patternProperties',
  r'$defs',
  'definitions',
  'schemas',
  'paths',
  'webhooks',
  // The maps of objects that hold schemas: `responses: {default: …}`.
  'responses',
  'parameters',
  'requestBodies',
  'headers',
  'callbacks',
  'pathItems',
  'mediaTypes',
  'encoding',
};

/// The keywords whose schemas are read with the one they are in: those of
/// another (`$defs`, `definitions`) are read where a reference reaches them.
const applicators = {
  'allOf', 'anyOf', 'oneOf', 'not', 'if', 'then', 'else', //
  'properties', 'patternProperties', 'additionalProperties',
  'unevaluatedProperties', 'propertyNames', 'dependentSchemas',
  'items', 'prefixItems', 'unevaluatedItems', 'contains',
};

/// The resources and anchors of the files read (3.1, 3.2: a 3.0 Schema
/// Object has none of them).
final class Resources(
  /// The document's version.
  final OasVersion version,
) {
  /// `$anchor`s and `$dynamicAnchor`s (both plain-name fragments), by
  /// `resource#name`.
  final Map<String, Node> _anchors = {};

  /// The `$dynamicAnchor`s, by `resource#name`.
  final Set<String> _dynamicAnchors = {};

  /// The resources that have each name as a `$dynamicAnchor`.
  final Map<String, Set<Uri>> _dynamic = {};

  /// The resource each schema with an `$id` is, by the schema's identity
  /// (a YAML alias is the schema it names, wherever it is).
  final Map<Object, Uri> _own = Map.identity();

  /// Whether a `$dynamicRef` is in the files read.
  bool _dynamicRefs = false;

  /// Whether there are `$dynamicAnchor`s.
  bool get hasDynamicAnchors => _dynamicAnchors.isNotEmpty;

  /// Whether there are `$dynamicAnchor`s and `$dynamicRef`s.
  bool get readsScope => _dynamicAnchors.isNotEmpty && _dynamicRefs;

  /// The anchor `resource#name`, or `null`.
  Node? anchor(String uri) => _anchors[uri];

  /// Whether [uri] names a `$dynamicAnchor`.
  bool isDynamicAnchor(String uri) => _dynamicAnchors.contains(uri);

  /// Whether what a `$dynamicRef` reaches can depend on [resource]: it has a
  /// `$dynamicAnchor` of a name another resource has too.
  bool isDynamic(Uri resource) => _dynamic.values.any(
    (resources) => resources.length > 1 && resources.contains(resource),
  );

  /// The resource the schema [value] is, by its `$id` (3.1, 3.2): resolved
  /// against the schemas around it, wherever it is reached from.
  Uri? ownOf(Object? value) => value == null ? null : _own[value];

  /// Adds the schema resources (`$id`) in [file] to [ids] and its anchors
  /// to the index, by absolute URI. Values of `default`, `example`,
  /// `examples`, `const` and `enum` are data, not schemas, unless the key
  /// names a property (in `properties`, `$defs`, …).
  void index(SourceFile file, Map<Uri, Node> ids) {
    if (!version.isJsonSchema) return;
    // The keys and indexes from the root to the value walked.
    final path = <Object>[];
    String pointer() =>
        path.fold('#', (at, token) => childPointer(at, '$token'));
    void walk(Object? value, Uri base, bool names) {
      if (value is List<Object?>) {
        for (var i = 0; i < value.length; i++) {
          path.add(i);
          walk(value[i], base, false);
          path.removeLast();
        }
        return;
      }
      if (value is! Map<String, Object?>) return;
      var here = base;
      // An `$id` that is not a URI reference cannot be referred to.
      final id = idUri(value[r'$id'], base);
      if (id != null) {
        here = id;
        ids.putIfAbsent(here, () => Node(file, pointer(), value, here));
        _own.putIfAbsent(value, () => here);
      }
      // A `$dynamicAnchor` is a plain-name fragment too.
      for (final key in const [r'$anchor', r'$dynamicAnchor']) {
        final anchor = value[key];
        if (anchor is String) {
          _anchors.putIfAbsent(
            '$here#$anchor',
            () => Node(file, pointer(), value, here),
          );
        }
      }
      final dynamic = value[r'$dynamicAnchor'];
      if (dynamic is String) {
        _dynamicAnchors.add('$here#$dynamic');
        (_dynamic[dynamic] ??= {}).add(here);
      }
      if (value.containsKey(r'$dynamicRef')) _dynamicRefs = true;
      for (final entry in value.entries) {
        final key = entry.key;
        if (!names && dataKeywords.contains(key)) continue;
        path.add(key);
        walk(entry.value, here, !names && nameKeywords.contains(key));
        path.removeLast();
      }
    }

    walk(file.root, file.base, false);
  }
}
