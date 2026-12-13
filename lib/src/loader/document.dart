import '../diagnostics.dart';
import 'json_parser.dart';
import 'pointer.dart';
import 'yaml_loader.dart';

/// The OpenAPI version of a document.
enum OasVersion {
  /// OpenAPI 3.0.x.
  v30,

  /// OpenAPI 3.1.x.
  v31,

  /// OpenAPI 3.2.x.
  v32;

  /// Whether this version's Schema Object is JSON Schema 2020-12.
  bool get isJsonSchema => this != v30;
}

/// Where a document is, and how to read the files its `$ref`s point to.
final class const DocumentSource({
  /// The document's absolute URL (`file:///…/openapi.yaml`).
  required final Uri url,

  /// The text of another file, by absolute URL. Without it, `$ref`s to
  /// other files are errors. Throws to report that a file cannot be read.
  final String Function(Uri url)? read,
});

/// A file read for the document: the document itself, or one a `$ref`
/// points to.
final class SourceFile._(
  /// Its URL, without fragment.
  final Uri url,

  /// The base URI of its content: its `$self` (3.2), resolved against
  /// [url], or [url].
  final Uri base,

  /// Its parsed value.
  final Object? root,

  /// How locations in it are written: `''` for the document, its path
  /// relative to the document for others (`schemas/User.yaml`).
  final String label,

  /// What tells its locations apart from other files' in [Node.key]: `''`
  /// for the document, a number for each other file read.
  final String id,
);

/// A value of the document at a location.
final class Node {
  /// Creates a node.
  new(this.file, String pointer, this.value, this.base, [this.scope = const []])
    : _pointer = pointer,
      _parent = null,
      _token = '';

  /// The member [_token] of [_parent].
  new _member(Node parent, this._token, this.value)
    : file = parent.file,
      base = parent.base,
      scope = parent.scope,
      _parent = parent;

  /// The file it is in.
  final SourceFile file;

  /// Its JSON Pointer in [file], as a fragment: `#`, `#/paths/~1users`.
  String get pointer => _pointer ??= childPointer(_parent!.pointer, _token);
  String? _pointer;

  /// The node it is a member of and its key there, of which [pointer] is
  /// made when it is first asked for.
  final Node? _parent;
  final String _token;

  /// Its value.
  final Object? value;

  /// The base URI its `$ref`s resolve against (the file, or an `$id`).
  final Uri base;

  /// The schema resources it is reached through, outermost first, after
  /// the document's own: JSON Schema's dynamic scope, which `$dynamicRef`
  /// reads.
  final List<Uri> scope;

  /// The location to report: `#/a/b`, or `other.yaml#/a/b`.
  String get at => '${file.label}$pointer';

  /// A key identifying the location (file and pointer).
  String get key => keyOf(file, pointer);

  /// The [key] of [pointer] in [file].
  static String keyOf(SourceFile file, String pointer) =>
      file.id.isEmpty ? pointer : '${file.id}$pointer';

  /// The value as an object, or `null`.
  Map<String, Object?>? get map {
    final v = value;
    return v is Map<String, Object?> ? v : null;
  }

  /// The value as an array, or `null`.
  List<Object?>? get list {
    final v = value;
    return v is List<Object?> ? v : null;
  }

  /// The member [token] of an object or array (its value `null` if absent).
  Node child(String token) {
    final v = value;
    Object? childValue;
    if (v is Map<String, Object?>) {
      childValue = v[token];
    } else if (v is List<Object?>) {
      final i = int.tryParse(token);
      childValue = i != null && i >= 0 && i < v.length ? v[i] : null;
    }
    return Node._member(this, token, childValue);
  }

  /// [child] for an object member that is present, else `null`.
  Node? member(String key) {
    final m = map;
    if (m == null || !m.containsKey(key)) return null;
    return child(key);
  }
}

/// What a reference reaches: the node, read where it is (its base URI, and
/// the dynamic scope with the resource it is in), and its URI.
final class const Located(
  /// The node.
  final Node node,

  /// The resource the reference names (an anchor's, for a plain name).
  final Uri resource,

  /// The fragment the reference has: a JSON Pointer, a plain name, or `''`.
  final String fragment,
) {
  /// Its absolute URI: `https://example.com/tree#node`.
  String get uri => '$resource#$fragment';
}

/// An OpenAPI document and the files it refers to.
final class Document._(
  /// The document's version.
  final OasVersion version,

  /// The document itself.
  final SourceFile main,
  final DocumentSource _source,

  /// Warnings and notes.
  final Diagnostics diagnostics,
) {
  /// Parses [text] (JSON when it starts with `{` or is blank, else YAML)
  /// and checks its version. Throws [GenerateError].
  factory parse(String text, DocumentSource source, Diagnostics diagnostics) {
    final url = source.url.removeFragment();
    final root = _parse(text, '', diagnostics);
    final rootMap = root is Map<String, Object?> ? root : null;
    if (rootMap == null) {
      throw const GenerateError('#', 'an OpenAPI document is an object');
    }
    final version = _version(rootMap);
    final base = _selfOf(version, root, url, '');
    final main = SourceFile._(url, base, root, '', '');
    final document = Document._(version, main, source, diagnostics);
    document._files[url] = main;
    document._files[base] = main;
    document._index(main, document._resources);
    return document;
  }

  /// The base URI of the file [url] whose value is [root] (labelled [label]
  /// in locations): its `$self` (3.2), resolved against [url], or [url].
  /// Throws [GenerateError] for a `$self` that is not a URI reference.
  static Uri _selfOf(OasVersion version, Object? root, Uri url, String label) {
    if (version != OasVersion.v32 ||
        root is! Map<String, Object?> ||
        !root.containsKey(r'$self')) {
      return url;
    }
    final at = '$label#/\$self';
    const message = r'$self must be a URI reference';
    final self = root[r'$self'];
    if (self is! String) throw GenerateError(at, message);
    try {
      return url.resolveUri(_uriReference(self, at, r'$self')).removeFragment();
    } on GenerateError {
      throw GenerateError(at, message);
    }
  }

  final Map<Uri, SourceFile> _files = {};

  /// The document's schema resources (`$id`), by URI; another file's are
  /// known inside that file alone ([_idsIn]).
  final Map<Uri, Node> _resources = {};

  /// The schema resources of the file each base URI in another file is in:
  /// its URL, or a resource it declares.
  final Map<Uri, Map<Uri, Node>> _idsIn = {};

  /// `$anchor`s and `$dynamicAnchor`s (both plain-name fragments), by
  /// `resource#name`.
  final Map<String, Node> _anchors = {};

  /// The `$dynamicAnchor`s, by `resource#name`.
  final Set<String> _dynamicAnchors = {};

  /// The resource each schema with an `$id` is, by the schema's identity
  /// (a YAML alias is the schema it names, wherever it is).
  final Map<Object, Uri> _own = Map.identity();

  /// Whether a `$dynamicRef` is in the files read.
  bool _dynamicRefs = false;

  /// The names [dynamicNames] found, by node.
  final Map<String, Set<String>> _dynamicNames = {};

  /// The base URI of the document: its `$self` (3.2), resolved against its
  /// URL, or the URL.
  Uri get documentBase => main.base;

  /// The document's root.
  Node get root => Node(main, '#', main.root, documentBase);

  /// Where the value at [at] (as [Node.at] writes it) is, for document
  /// order ([comparePlaces]): the place of its file among those read, then
  /// of each key or item on the way among its parent's.
  List<int> placeOf(String at) {
    final hash = at.indexOf('#');
    final label = at.substring(0, hash);
    final files = _files.values.toList();
    final f = files.indexWhere((file) => file.label == label);
    final place = [f];
    var current = files[f].root;
    for (final raw in at.substring(hash + 1).split('/').skip(1)) {
      final token = unescapeToken(raw);
      if (current is List<Object?>) {
        final i = int.parse(token);
        place.add(i);
        current = current[i];
      } else {
        final map = current as Map<String, Object?>;
        place.add(map.keys.toList().indexOf(token));
        current = map[token];
      }
    }
    return place;
  }

  /// Whether the dynamic scope a schema is read in can change what it
  /// admits: there are `$dynamicAnchor`s and `$dynamicRef`s.
  bool get readsScope => _dynamicAnchors.isNotEmpty && _dynamicRefs;

  /// The node [ref] (a `$ref` at [at]) points to. Throws [GenerateError].
  Node resolve(Node at, String ref) => locate(at, ref).node;

  /// What [ref] (a `$ref` or `$dynamicRef` in the schema at [at]) reaches,
  /// against [at]'s base URI: a JSON Pointer (`#/components/…`), an anchor
  /// (`#node`), an `$id`, or another file, optionally followed by a pointer
  /// into it (`defs/a.yaml#/b`). Throws [GenerateError].
  Located locate(Node at, String ref) {
    final from = enter(at);
    final (node, base, resource, fragment) =
        (_targets[from.base] ??= {})[ref] ??= _target(from.base, at, ref);
    return _reached(from, node, base, resource, fragment);
  }

  /// What each `ref` reaches against each base URI ([_target]).
  final Map<Uri, Map<String, (Node, Uri, Uri, String)>> _targets = {};

  /// What [ref] (at [at]) reaches against the base URI [from]: the node, its
  /// base URI, the resource [ref] names and its fragment. Throws
  /// [GenerateError].
  (Node, Uri, Uri, String) _target(Uri from, Node at, String ref) {
    final refUri = _uriReference(ref, at.at, r'$ref');
    final target = from.resolveUri(refUri);
    final named = target.removeFragment();
    // A reference by the URL the document was read from means the document.
    final resource = named == main.url ? documentBase : named;
    final fragment = target.hasFragment ? target.fragment : '';
    // The file the reference is in declares the resource, or the document
    // does, or it is a file.
    final doc = resource == documentBase
        ? root
        : _idsIn[from]?[resource] ??
              _resources[resource] ??
              _fileRoot(resource, at);
    if (fragment.isEmpty) return (doc, doc.base, resource, '');
    final tokens = pointerTokens(fragment);
    if (tokens == null) {
      // A plain name is an anchor in the resource: a file whose root has an
      // `$id` is that resource.
      final scope = version.isJsonSchema
          ? (_ownOf(doc.value) ?? doc.base)
          : doc.base;
      final anchor = version.isJsonSchema ? _anchors['$scope#$fragment'] : null;
      if (anchor == null) {
        throw GenerateError(at.at, '\$ref target not found: $ref');
      }
      return (anchor, scope, scope, fragment);
    }
    var node = doc;
    var base = doc.base;
    for (final token in tokens) {
      // The nearest `$id` on the way is the base of the target.
      if (version.isJsonSchema) base = _idUri(node.map?[r'$id'], base) ?? base;
      final map = node.map;
      final list = node.list;
      if (map != null && map.containsKey(token)) {
        node = node.child(token);
      } else if (list != null &&
          _arrayIndex.hasMatch(token) &&
          int.parse(token) < list.length) {
        node = node.child(token);
      } else {
        throw GenerateError(at.at, '\$ref target not found: $ref');
      }
    }
    return (node, base, resource, fragment);
  }

  /// [node], read from [from] where it is: with the base URI [base], in the
  /// dynamic scope of [from] and the resource it is in.
  Located _reached(
    Node from,
    Node node,
    Uri base,
    Uri resource,
    String fragment,
  ) {
    final last = from.scope.isEmpty ? documentBase : from.scope.last;
    final scope = last == base ? from.scope : [...from.scope, base];
    return Located(
      Node(node.file, node.pointer, node.value, base, scope),
      resource,
      fragment,
    );
  }

  /// The resource the schema [value] is, by its `$id` (3.1, 3.2): resolved
  /// against the schemas around it, wherever it is reached from.
  Uri? _ownOf(Object? value) => value == null ? null : _own[value];

  /// [node] read in its own resource, where it is one (an `$id`, 3.1 and
  /// 3.2): `$ref`s in it resolve against its URI, which joins the dynamic
  /// scope. Any other node is itself.
  Node enter(Node node) {
    if (!version.isJsonSchema) return node;
    final own = _ownOf(node.value);
    if (own == null) return node;
    final last = node.scope.isEmpty ? documentBase : node.scope.last;
    if (last == own && node.base == own) return node;
    return Node(
      node.file,
      node.pointer,
      node.value,
      own,
      last == own ? node.scope : [...node.scope, own],
    );
  }

  /// Whether [uri] names a `$dynamicAnchor`.
  bool isDynamicAnchor(String uri) => _dynamicAnchors.contains(uri);

  /// The `$dynamicAnchor` named [name] a `$dynamicRef` reaches in [scope]:
  /// the outermost resource's, the document's first; `null` where none has
  /// one.
  String? dynamicTarget(String name, List<Uri> scope) {
    for (final resource in [documentBase, ...scope]) {
      final uri = '$resource#$name';
      if (_dynamicAnchors.contains(uri)) return uri;
    }
    return null;
  }

  /// Whether a `$dynamicRef` in the schema [target] reaches (through its
  /// references) reaches another `$dynamicAnchor` read from [site] than
  /// read from the document: then it is written out where it is used.
  bool rescoped(Node site, Located target) {
    if (_dynamicAnchors.isEmpty || site.scope.isEmpty) return false;
    final base = target.node.base;
    final names = _dynamicNames.putIfAbsent(
      target.node.key,
      () => dynamicNames(target.node),
    );
    for (final name in names) {
      if (dynamicTarget(name, [...site.scope, base]) !=
          dynamicTarget(name, [base])) {
        return true;
      }
    }
    return false;
  }

  /// The names of the `$dynamicAnchor`s the `$dynamicRef`s in the schema
  /// [node] reach, through its references.
  Set<String> dynamicNames(Node node) {
    final names = <String>{};
    final seen = <String>{};
    // With [named], the keys of [node] are names, not keywords.
    void walk(Node node, [bool named = false]) {
      final value = node.value;
      if (value is List<Object?>) {
        for (var i = 0; i < value.length; i++) {
          walk(node.child('$i'));
        }
        return;
      }
      if (value is! Map<String, Object?>) return;
      final here = enter(node);
      for (final key in const [r'$ref', r'$dynamicRef']) {
        final ref = value[key];
        if (ref is! String) continue;
        final found = locate(here, ref);
        if (key == r'$dynamicRef' && isDynamicAnchor(found.uri)) {
          names.add(found.fragment);
        }
        if (seen.add(found.uri)) walk(found.node);
      }
      for (final key in value.keys) {
        if (!named && _data.contains(key)) continue;
        walk(here.child(key), !named && _names.contains(key));
      }
    }

    walk(node);
    return names;
  }

  /// The root of the file [url], read once.
  Node _fileRoot(Uri url, Node at) {
    final file = _files[url] ?? _load(url, at);
    return Node(file, '#', file.root, file.base);
  }

  SourceFile _load(Uri url, Node at) {
    final read = _source.read;
    if (url.scheme != 'file') {
      throw GenerateError(
        at.at,
        'cannot read ${_name(url)}: only local files are read',
      );
    }
    if (read == null) {
      throw GenerateError(
        at.at,
        'cannot read ${_name(url)}: no read function was given',
      );
    }
    String text;
    try {
      text = read(url);
    } on Object catch (e) {
      throw GenerateError(at.at, 'cannot read ${_name(url)}: $e');
    }
    final label = _name(url);
    final root = _parse(text, label, diagnostics);
    final base = _selfOf(version, root, url, label);
    final file = SourceFile._(url, base, root, label, '${_files.length}');
    _files[url] = file;
    // Its `$id`s are known inside it alone, whatever files were read before,
    // and so is its `$self`: it is known by where it is read, not found by
    // its `$self`, which may not be a file.
    final ids = <Uri, Node>{};
    _index(file, ids);
    ids.putIfAbsent(base, () => Node(file, '#', root, base));
    for (final uri in [url, ...ids.keys]) {
      _idsIn.putIfAbsent(uri, () => ids);
    }
    return file;
  }

  /// A file's URL as written in locations: relative to the document.
  String _name(Uri url) {
    final mainPath = main.url.pathSegments;
    if (url.scheme == main.url.scheme && url.scheme == 'file') {
      final segments = url.pathSegments;
      var common = 0;
      while (common < segments.length - 1 &&
          common < mainPath.length - 1 &&
          segments[common] == mainPath[common]) {
        common++;
      }
      final up = mainPath.length - 1 - common;
      return [
        for (var i = 0; i < up; i++) '..',
        ...segments.skip(common),
      ].join('/');
    }
    return '$url';
  }

  /// Adds the schema resources (`$id`) in [file] to [ids] and its anchors
  /// to the index, by absolute URI (3.1, 3.2: a 3.0 Schema Object has none
  /// of them). Values of `default`, `example`, `examples`, `const` and
  /// `enum` are data, not schemas, unless the key names a property (in
  /// `properties`, `$defs`, …).
  void _index(SourceFile file, Map<Uri, Node> ids) {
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
      final id = _idUri(value[r'$id'], base);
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
      if (dynamic is String) _dynamicAnchors.add('$here#$dynamic');
      if (value.containsKey(r'$dynamicRef')) _dynamicRefs = true;
      for (final entry in value.entries) {
        final key = entry.key;
        if (!names && _data.contains(key)) continue;
        path.add(key);
        walk(entry.value, here, !names && _names.contains(key));
        path.removeLast();
      }
    }

    walk(file.root, file.base, false);
  }

  /// The resource the `$id` [id] names, resolved against [base]; `null`
  /// for one that is not a URI reference.
  static Uri? _idUri(Object? id, Uri base) {
    if (id is! String) return null;
    try {
      return base.resolveUri(_uriReference(id, '', r'$id')).removeFragment();
    } on GenerateError {
      return null;
    }
  }

  static Object? _parse(String text, String label, Diagnostics diagnostics) {
    // A byte order mark before the text is not part of it.
    final source = text.startsWith('\u{FEFF}') ? text.substring(1) : text;
    final trimmed = source.trimLeft();
    final json = trimmed.isEmpty || trimmed.startsWith('{');
    try {
      if (json) return parseJson(source);
      return parseYaml(
        source,
        (at, message) => diagnostics.warn('$label$at', message),
      );
    } on JsonSyntaxError catch (e) {
      throw GenerateError(
        label.isEmpty
            ? '${e.line}:${e.column}'
            : '$label:${e.line}:${e.column}',
        e.message,
      );
    }
  }

  static OasVersion _version(Map<String, Object?> root) {
    if (root.containsKey('swagger')) {
      throw const GenerateError(
        '#/swagger',
        'Swagger 2.0 is not supported (convert it to OpenAPI 3.x first)',
      );
    }
    final openapi = root['openapi'];
    if (!root.containsKey('openapi')) {
      throw const GenerateError('#', 'missing openapi version field');
    }
    if (openapi is! String) {
      throw const GenerateError('#/openapi', 'openapi must be a string');
    }
    final match = RegExp(r'^3\.([012])\.\d+(-.+)?$').firstMatch(openapi);
    if (match == null) {
      throw GenerateError(
        '#/openapi',
        'unsupported OpenAPI version "$openapi" (3.0.x, 3.1.x or 3.2.x required)',
      );
    }
    return switch (match.group(1)) {
      '0' => OasVersion.v30,
      '1' => OasVersion.v31,
      _ => OasVersion.v32,
    };
  }
}

/// Keywords whose values are data, not schemas: their `$id`s name nothing.
const _data = {'default', 'example', 'examples', 'const', 'enum'};

/// Keywords and fields whose values map names to schemas or other objects,
/// so their keys are names.
const _names = {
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

/// A pointer's token that is an index of an array.
final _arrayIndex = RegExp(r'^(0|[1-9][0-9]*)$');

/// A `%` without two hex digits after it.
final _lonePercent = RegExp('%(?![0-9A-Fa-f]{2})');

Uri _uriReference(String text, String at, String what) {
  final Uri uri;
  try {
    uri = Uri.parse(text);
  } on FormatException {
    throw GenerateError(at, '$what is not a URI reference: $text');
  }
  // `Uri.parse` takes a `%` without two hex digits after it for itself.
  if (_lonePercent.hasMatch(text)) {
    throw GenerateError(at, '$what has a malformed percent-encoding: $text');
  }
  try {
    Uri.decodeComponent(uri.path);
    Uri.decodeComponent(uri.fragment);
  } on FormatException {
    throw GenerateError(at, '$what has a malformed percent-encoding: $text');
  }
  return uri;
}
