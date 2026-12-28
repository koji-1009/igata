/// An OpenAPI document and the files it refers to, and what its references
/// reach. A node and the files read are `nodes.dart`; a file's text
/// (`document_text.dart`) and the resources and anchors in it
/// (`resources.dart`) are read apart.
library;

import '../diagnostics.dart';
import 'document_text.dart';
import 'nodes.dart';
import 'pointer.dart';
import 'resources.dart';

export 'nodes.dart';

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
    final root = parseDocumentText(text, '', diagnostics);
    final rootMap = root is Map<String, Object?> ? root : null;
    if (rootMap == null) {
      throw const GenerateError('#', 'an OpenAPI document is an object');
    }
    final version = readVersion(rootMap);
    final base = selfOf(version, root, url, '');
    final main = SourceFile(url, base, root, '', '');
    final document = Document._(version, main, source, diagnostics);
    document._files[url] = main;
    document._files[base] = main;
    document._index.index(main, document._resources);
    return document;
  }

  final Map<Uri, SourceFile> _files = {};

  /// The resources and anchors of the files read.
  final Resources _index = Resources(version);

  /// The document's schema resources (`$id`), by URI; another file's are
  /// known inside that file alone ([_idsIn]).
  final Map<Uri, Node> _resources = {};

  /// The schema resources of the file each base URI in another file is in:
  /// its URL, or a resource it declares.
  final Map<Uri, Map<Uri, Node>> _idsIn = {};

  /// The names [dynamicNames] found, by node.
  final Map<String, Set<String>> _dynamicNames = {};

  /// The base URI of the document: its `$self` (3.2), resolved against its
  /// URL, or the URL.
  Uri get documentBase => main.base;

  /// The document's root.
  Node get root => Node(main, '#', main.root, documentBase);

  /// Where the value at [at] (as [Node.at] writes it) is, for document
  /// order ([comparePlaces]): the place of its file among those read, then
  /// of each key or item on the way among its parent's. An operation of a
  /// path whose Path Item is a `$ref` is written elsewhere: it is first in
  /// that path.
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
      } else if (current is Map<String, Object?>) {
        place.add(current.keys.toList().indexOf(token));
        current = current[token];
      }
    }
    return place;
  }

  /// Whether the dynamic scope a schema is read in can change what it
  /// admits: there are `$dynamicAnchor`s and `$dynamicRef`s.
  bool get readsScope => _index.readsScope;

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
    final refUri = uriReference(ref, at.at, r'$ref');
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
          ? (_index.ownOf(doc.value) ?? doc.base)
          : doc.base;
      final anchor = version.isJsonSchema
          ? _index.anchor('$scope#$fragment')
          : null;
      if (anchor == null) {
        throw GenerateError(at.at, '\$ref target not found: $ref');
      }
      return (anchor, scope, scope, fragment);
    }
    var node = doc;
    var base = doc.base;
    for (final token in tokens) {
      // The nearest `$id` on the way is the base of the target.
      if (version.isJsonSchema) {
        base =
            _index.ownOf(node.value) ?? idUri(node.map?[r'$id'], base) ?? base;
      }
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
    return Located(
      Node(
        node.file,
        node.pointer,
        node.value,
        base,
        _within(from.scope, base),
      ),
      resource,
      fragment,
    );
  }

  /// [node] read in its own resource, where it is one (an `$id`, 3.1 and
  /// 3.2): `$ref`s in it resolve against its URI, which joins the dynamic
  /// scope. Any other node is itself.
  Node enter(Node node) {
    if (!version.isJsonSchema) return node;
    final own = _index.ownOf(node.value);
    if (own == null) return node;
    final scope = _within(node.scope, own);
    if (identical(scope, node.scope) && node.base == own) return node;
    return Node(node.file, node.pointer, node.value, own, scope);
  }

  /// [scope] and [resource], which is read in it: each resource a
  /// `$dynamicRef` can depend on ([Resources.isDynamic]) once, as it reaches
  /// the outermost. So schemas that refer to each other are not new ones each
  /// time around.
  List<Uri> _within(List<Uri> scope, Uri resource) =>
      resource == documentBase ||
          !_index.isDynamic(resource) ||
          scope.contains(resource)
      ? scope
      : [...scope, resource];

  /// The key a schema's reading is kept by: the location of [node], and the
  /// dynamic scope it is read in where a `$dynamicRef` can read that.
  String scopedKey(Node node) => readsScope && node.scope.isNotEmpty
      ? '${node.key} ${node.scope.join(' ')}'
      : node.key;

  /// What the `$ref` and `$dynamicRef` of the schema at [here] reach (a
  /// `$dynamicRef` in 3.1 and 3.2, which have it; [dynamicReach]).
  List<Located> targets(Node here) {
    final out = <Located>[];
    final ref = here.child(r'$ref').value;
    if (ref is String) out.add(locate(here, ref));
    final dynamicRef = here.child(r'$dynamicRef').value;
    if (version.isJsonSchema && dynamicRef is String) {
      out.add(dynamicReach(here, dynamicRef));
    }
    return out;
  }

  /// What the `$dynamicRef` [ref] in the schema at [node] reaches: what a
  /// `$ref` would, but where that is a `$dynamicAnchor`, the one of that
  /// name in the outermost resource the value is reached through.
  Located dynamicReach(Node node, String ref) {
    var found = locate(node, ref);
    if (isDynamicAnchor(found.uri)) {
      final outer = dynamicTarget(found.fragment, node.scope);
      if (outer != null) found = locate(node, outer);
    }
    return found;
  }

  /// Whether [uri] names a `$dynamicAnchor`.
  bool isDynamicAnchor(String uri) => _index.isDynamicAnchor(uri);

  /// The `$dynamicAnchor` named [name] a `$dynamicRef` reaches in [scope]:
  /// the outermost resource's, the document's first; `null` where none has
  /// one.
  String? dynamicTarget(String name, List<Uri> scope) {
    for (final resource in [documentBase, ...scope]) {
      final uri = '$resource#$name';
      if (_index.isDynamicAnchor(uri)) return uri;
    }
    return null;
  }

  /// Whether a `$dynamicRef` in the schema [target] reaches (through its
  /// references) reaches another `$dynamicAnchor` read from [site] than
  /// read from the document: then it is written out where it is used.
  bool rescoped(Node site, Located target) {
    if (!_index.hasDynamicAnchors || site.scope.isEmpty) return false;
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
        if (!named && !applicators.contains(key)) continue;
        walk(here.child(key), !named && nameKeywords.contains(key));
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
    final label = relativeName(url, main.url);
    if (url.scheme != 'file') {
      throw GenerateError(
        at.at,
        'cannot read $label: only local files are read',
      );
    }
    if (read == null) {
      throw GenerateError(
        at.at,
        'cannot read $label: no read function was given',
      );
    }
    String text;
    try {
      text = read(url);
    } on Object catch (e) {
      throw GenerateError(at.at, 'cannot read $label: $e');
    }
    final root = parseDocumentText(text, label, diagnostics);
    final base = selfOf(version, root, url, label);
    final file = SourceFile(url, base, root, label, '${_files.length}');
    _files[url] = file;
    // Its `$id`s are known inside it alone, whatever files were read before,
    // and so is its `$self`: it is known by where it is read, not found by
    // its `$self`, which may not be a file.
    final ids = <Uri, Node>{};
    _index.index(file, ids);
    ids.putIfAbsent(base, () => Node(file, '#', root, base));
    for (final uri in [url, ...ids.keys]) {
      _idsIn.putIfAbsent(uri, () => ids);
    }
    return file;
  }
}

/// A pointer's token that is an index of an array.
final _arrayIndex = RegExp(r'^(0|[1-9][0-9]*)$');
