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

/// The resources and anchors of the files read (3.1, 3.2: a 3.0 Schema
/// Object has none of them). Those of a file are its own: two files may
/// declare one URI.
final class Resources(
  /// The document's version.
  final OasVersion version,
) {
  /// The schemas with an `$id`, by the file's id and their URI.
  final Map<(String, Uri), Node> _ids = {};

  /// `$anchor`s and `$dynamicAnchor`s (both plain-name fragments), by the
  /// file's id and `resource#name`.
  final Map<(String, String), Node> _anchors = {};

  /// The `$dynamicAnchor`s, by the file's id and `resource#name`.
  final Map<(String, String), Node> _dynamicAnchors = {};

  /// The resource each schema with an `$id` is, by its place ([Node.key]): a
  /// YAML alias is a schema of its own wherever it is.
  final Map<String, Uri> _own = {};

  /// The values read as schemas, or objects that hold some: the files' roots
  /// and what [reach] added.
  final List<Node> roots = [];

  /// The places of [roots].
  final Set<String> _rootKeys = {};

  /// The names of the `$dynamicAnchor`s of the resources that have some.
  final Map<Resource, Set<String>> _dynamicNames = {};

  /// The resources that have a `$dynamicAnchor` of each name.
  final Map<String, Set<Resource>> _dynamicOwners = {};

  /// Whether a `$dynamicRef` is in the files read.
  bool _dynamicRefs = false;

  /// Whether there are `$dynamicAnchor`s.
  bool get hasDynamicAnchors => _dynamicAnchors.isNotEmpty;

  /// Whether there are `$dynamicAnchor`s and `$dynamicRef`s.
  bool get readsScope => _dynamicAnchors.isNotEmpty && _dynamicRefs;

  /// The schema of the `$id` [uri] in [file], or `null`.
  Node? id(SourceFile file, Uri uri) => _ids[(file.id, uri)];

  /// The anchor `resource#name` in [file], or `null`.
  Node? anchor(SourceFile file, String uri) => _anchors[(file.id, uri)];

  /// The `$dynamicAnchor` named [name] of [resource], or `null`.
  Node? dynamicAnchor(Resource resource, String name) =>
      _dynamicAnchors[(resource.$1, '${resource.$2}#$name')];

  /// The names of the `$dynamicAnchor`s of [resource].
  Set<String> dynamicNamesOf(Resource resource) =>
      _dynamicNames[resource] ?? const {};

  /// Whether several resources have a `$dynamicAnchor` named [name].
  bool isShared(String name) => _dynamicOwners[name]!.length > 1;

  /// The resource the schema at [node] is, by its `$id` (3.1, 3.2): resolved
  /// against the schemas around it.
  Uri? ownOf(Node node) => _own.isEmpty ? null : _own[node.key];

  /// Adds the resources and anchors in [root], read as a schema or an object
  /// that holds some, against its base URI. Values of `default`, `example`,
  /// `examples`, `const` and `enum` are data, not schemas, unless the key
  /// names a property (in `properties`, `$defs`, …).
  void index(Node root) {
    if (!version.isJsonSchema || !_rootKeys.add(root.key)) return;
    roots.add(root);
    final file = root.file;
    _walk(root, (value, base, pointer) {
      var here = base;
      Node node() => Node(file, pointer(), value, here);
      // An `$id` that is not a URI reference cannot be referred to.
      final id = idUri(value[r'$id'], base);
      if (id != null) {
        here = id;
        _ids.putIfAbsent((file.id, here), node);
        _own.putIfAbsent(Node.keyOf(file, pointer()), () => here);
      }
      // A `$dynamicAnchor` is a plain-name fragment too.
      for (final key in const [r'$anchor', r'$dynamicAnchor']) {
        final anchor = value[key];
        if (anchor is String) {
          _anchors.putIfAbsent((file.id, '$here#$anchor'), node);
        }
      }
      final dynamic = value[r'$dynamicAnchor'];
      if (dynamic is String) {
        _dynamicAnchors.putIfAbsent((file.id, '$here#$dynamic'), node);
        (_dynamicNames[(file.id, here)] ??= {}).add(dynamic);
        (_dynamicOwners[dynamic] ??= {}).add((file.id, here));
      }
      if (value.containsKey(r'$dynamicRef')) _dynamicRefs = true;
      return here;
    });
  }

  /// [index]es [node], which a `$ref` leads to: it is a schema, or an object
  /// that holds some, also where its key says that it is data (`default`) or
  /// that its own keys are names (a schema named `headers`).
  void reach(Node node) {
    var names = false;
    for (final raw in node.pointer.split('/').skip(1)) {
      final token = unescapeToken(raw);
      if (!names && dataKeywords.contains(token)) return index(node);
      names = !names && nameKeywords.contains(token);
    }
    if (names) index(node);
  }

  /// The URIs that the `$id`s of [file] say, those in its data too: a `$ref`
  /// may lead there, which makes it a schema.
  Set<Uri> written(SourceFile file) => _written[file] ??= () {
    final out = <Uri>{};
    void read(Object? value, Uri base) {
      if (value is List<Object?>) {
        for (final item in value) {
          read(item, base);
        }
      } else if (value is Map<String, Object?>) {
        final id = idUri(value[r'$id'], base);
        if (id != null) out.add(id);
        for (final item in value.values) {
          read(item, id ?? base);
        }
      }
    }

    read(file.root, file.base);
    return out;
  }();

  /// What [written] found.
  final Map<SourceFile, Set<Uri>> _written = {};

  /// The `$ref`s and `$dynamicRef`s in [root], as [index] reads it, each with
  /// the object that has it.
  List<(Node, String)> references(Node root) {
    final out = <(Node, String)>[];
    _walk(root, (value, base, pointer) {
      final here = idUri(value[r'$id'], base) ?? base;
      for (final key in const [r'$ref', r'$dynamicRef']) {
        if (value[key] case final String ref) {
          out.add((Node(root.file, pointer(), value, here), ref));
        }
      }
      return here;
    });
    return out;
  }

  /// Calls [visit] for each object in [root] that is no data, with the base
  /// URI around it and what gives its pointer; it returns its own base URI.
  void _walk(
    Node root,
    Uri Function(Map<String, Object?> value, Uri base, String Function() at)
    visit,
  ) {
    // The keys and indexes from the root to the value walked.
    final path = <Object>[];
    String pointer() =>
        path.fold(root.pointer, (at, token) => childPointer(at, '$token'));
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
      final here = visit(value, base, pointer);
      for (final entry in value.entries) {
        final key = entry.key;
        if (!names && dataKeywords.contains(key)) continue;
        path.add(key);
        walk(entry.value, here, !names && nameKeywords.contains(key));
        path.removeLast();
      }
    }

    walk(root.value, root.base, false);
  }
}
