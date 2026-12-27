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
    document._index.index(document.root);
    return document;
  }

  final Map<Uri, SourceFile> _files = {};

  /// The resources and anchors of the files read. The document's `$id`s are
  /// known in every file, another file's inside that file alone.
  final Resources _index = Resources(version);

  /// Whether every reference was followed, and those of the document
  /// ([_follow]).
  bool _followed = false;
  bool _mainFollowed = false;

  /// The names [dynamicNames] found, by node.
  final Map<String, Set<(String, String)>> _dynamicNames = {};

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
        (_targets[(from.file.id, from.base)] ??= {})[ref] ??= _found(from, ref);
    return _reached(from, node, base, resource, fragment);
  }

  /// What each `ref` reaches in each file against each base URI ([_target]).
  final Map<(String, Uri), Map<String, (Node, Uri, Uri, String)>> _targets = {};

  /// [_target], also where the `$id` or anchor [ref] names is in what only
  /// another `$ref` says is a schema (`#/x-shapes/default`).
  (Node, Uri, Uri, String) _found(Node at, String ref) {
    try {
      return _target(at, ref);
    } on GenerateError {
      if (_followed || !version.isJsonSchema) rethrow;
      _followAll();
      return _target(at, ref);
    }
  }

  /// Follows every reference in all files, once ([_follow]).
  void _followAll() {
    if (_followed) return;
    _followed = true;
    _follow();
  }

  /// Follows every reference in [file], or in all files where it is `null`,
  /// and in what they reach, so that all schemas they lead to are indexed;
  /// again while that finds more, which others may name. One that reaches
  /// nothing is an error where it is read, not here. Those of one [file] read
  /// no other: what they alone need may not be needed.
  void _follow([SourceFile? file]) {
    var known = 0;
    while (known < _index.roots.length) {
      known = _index.roots.length;
      final roots = [
        for (final root in _index.roots)
          if (file == null || root.file == file) root,
      ];
      for (final (at, ref) in roots.expand(_index.references)) {
        try {
          _target(at, ref, reading: file == null);
        } on GenerateError {
          continue;
        }
      }
    }
  }

  /// What [ref] (at [at]) reaches against the base URI of [at]: the node, its
  /// base URI, the resource [ref] names and its fragment. Throws
  /// [GenerateError], also for a file not read yet unless [reading].
  (Node, Uri, Uri, String) _target(Node at, String ref, {bool reading = true}) {
    final refUri = uriReference(ref, at.at, r'$ref');
    final target = at.base.resolveUri(refUri);
    final named = target.removeFragment();
    // A reference by the URL the document was read from means the document.
    final resource = named == main.url ? documentBase : named;
    final fragment = target.hasFragment ? target.fragment : '';
    // The file the reference is in declares the resource, or the document
    // does, or it is a file.
    final doc = resource == documentBase
        ? root
        : resource == at.file.base
        ? _rootOf(at.file)
        : _idOf(at.file, resource) ?? _fileRoot(resource, at, reading: reading);
    if (fragment.isEmpty) return (doc, doc.base, resource, '');
    final tokens = pointerTokens(fragment);
    if (tokens == null) {
      // A plain name is an anchor in the resource: a file whose root has an
      // `$id` is that resource.
      final scope = _index.ownOf(doc) ?? doc.base;
      final anchor = _index.anchor(doc.file, '$scope#$fragment');
      if (anchor == null) {
        throw GenerateError(at.at, '\$ref target not found: $ref');
      }
      return (anchor, scope, scope, fragment);
    }
    var node = doc;
    var base = doc.base;
    for (final token in tokens) {
      final map = node.map;
      // The nearest `$id` on the way is the base of the target, resolved once,
      // where the schema is indexed.
      if (map?[r'$id'] is String) {
        _index.reach(Node(node.file, node.pointer, map, base));
        base = _index.ownOf(node) ?? base;
      }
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
    node = Node(node.file, node.pointer, node.value, base);
    _index.reach(node);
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
    final scope = _within(from.scope, (node.file.id, base));
    return Located(
      Node(node.file, node.pointer, node.value, base, scope),
      resource,
      fragment,
    );
  }

  /// [node] read in its own resource, where it is one (an `$id`, 3.1 and
  /// 3.2): `$ref`s in it resolve against its URI, which joins the dynamic
  /// scope. Any other node is itself.
  Node enter(Node node) {
    if (!version.isJsonSchema) return node;
    final own = _index.ownOf(node);
    if (own == null) return node;
    final scope = _within(node.scope, (node.file.id, own));
    if (identical(scope, node.scope) && node.base == own) return node;
    return Node(node.file, node.pointer, node.value, own, scope);
  }

  /// The document as a resource: the first of each dynamic scope.
  Resource get _document => (main.id, documentBase);

  /// [scope] and [resource], which is read in it: [scope] itself where that
  /// changes nothing a `$dynamicRef` reaches, which is the outermost
  /// `$dynamicAnchor` of its name: each of [resource]'s is one's around it
  /// too, or the only one of its name. So schemas that refer to each other
  /// through resources are read in as many scopes as differ, not in a new one
  /// each time around, nor in one for each way to them.
  DynamicScope _within(DynamicScope scope, Resource resource) {
    final names = _index.dynamicNamesOf(resource);
    if (names.isEmpty) return scope;
    // A file not read yet may have a name too.
    _followAll();
    final added = [
      for (final name in names)
        if (_index.isShared(name) && dynamicTarget(name, scope) == null)
          (name, resource),
    ];
    if (added.isEmpty) return scope;
    return [...scope, ...added]..sort((a, b) => a.$1.compareTo(b.$1));
  }

  /// The key a schema's reading is kept by: the location of [node], and the
  /// dynamic scope it is read in where a `$dynamicRef` can read that.
  String scopedKey(Node node) => readsScope ? node.scopedKey : node.key;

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
    final found = locate(node, ref);
    if (!isDynamicAnchor(found)) return found;
    final name = found.fragment;
    final outer = dynamicTarget(name, node.scope);
    // By its place, as its URI may be another file's alone.
    return outer == null
        ? found
        : _reached(enter(node), outer, outer.base, outer.base, name);
  }

  /// Whether [found] was reached by the name of a `$dynamicAnchor`.
  bool isDynamicAnchor(Located found) =>
      _index.dynamicAnchor((
        found.node.file.id,
        found.resource,
      ), found.fragment) !=
      null;

  /// The schema of the `$dynamicAnchor` named [name] a `$dynamicRef` reaches
  /// in [scope]: the document's, or else that of the resource [scope] has for
  /// it; `null` where it has none.
  Node? dynamicTarget(String name, DynamicScope scope) {
    final own = _index.dynamicAnchor(_document, name);
    if (own != null) return own;
    for (final (named, resource) in scope) {
      if (named == name) return _index.dynamicAnchor(resource, name);
    }
    return null;
  }

  /// Whether a `$dynamicRef` in the schema [target] reaches (through its
  /// references) reaches another `$dynamicAnchor` read from [site] than
  /// read from the document: then it is written out where it is used.
  bool rescoped(Node site, Located target) {
    if (!_index.hasDynamicAnchors || site.scope.isEmpty) return false;
    final base = (target.node.file.id, target.node.base);
    final names = _dynamicNames.putIfAbsent(
      target.node.key,
      () => dynamicNames(target.node),
    );
    final here = _within(site.scope, base);
    final alone = _within(const [], base);
    // Where no resource in the scope has the name, it is the one written.
    return names.any(
      (n) =>
          (dynamicTarget(n.$1, here)?.key ?? n.$2) !=
          (dynamicTarget(n.$1, alone)?.key ?? n.$2),
    );
  }

  /// The names of the `$dynamicAnchor`s the `$dynamicRef`s in the schema
  /// [node] reach, through its references, each with the [Node.key] of the
  /// schema it reaches as a `$ref` would.
  Set<(String, String)> dynamicNames(Node node) {
    final names = <(String, String)>{};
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
        if (key == r'$dynamicRef' && isDynamicAnchor(found)) {
          names.add((found.fragment, found.node.key));
        }
        if (seen.add(found.node.key)) walk(found.node);
      }
      for (final key in value.keys) {
        if (!named && dataKeywords.contains(key)) continue;
        walk(here.child(key), !named && nameKeywords.contains(key));
      }
    }

    walk(node);
    return names;
  }

  /// The schema of the `$id` [resource] in [file], or else in the document,
  /// whose references are followed first: one may lead to it. So are those of
  /// every file where one of the two has that `$id` in what is data unless a
  /// reference leads there.
  Node? _idOf(SourceFile file, Uri resource) {
    Node? known() => _index.id(file, resource) ?? _index.id(main, resource);
    if (!version.isJsonSchema) return null;
    if (known() case final id?) return id;
    if (!_mainFollowed) {
      _mainFollowed = true;
      _follow(main);
      if (known() case final id?) return id;
    }
    if (_followed ||
        !{file, main}.any((f) => _index.written(f).contains(resource))) {
      return null;
    }
    _followAll();
    return known();
  }

  /// The root of the file [url], read once: an error where it is not yet and
  /// is not to be ([reading]).
  Node _fileRoot(Uri url, Node at, {required bool reading}) {
    final file = _files[url];
    if (file != null) return _rootOf(file);
    if (!reading) throw GenerateError(at.at, 'not read');
    return _rootOf(_load(url, at));
  }

  Node _rootOf(SourceFile file) => Node(file, '#', file.root, file.base);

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
    _index.index(_rootOf(file));
    if (version.isJsonSchema) _follow(file);
    return file;
  }
}

/// A pointer's token that is an index of an array.
final _arrayIndex = RegExp(r'^(0|[1-9][0-9]*)$');
