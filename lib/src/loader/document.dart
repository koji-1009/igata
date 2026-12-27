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

  /// What [scopedKey] is, by the schema's place, scope and base URI.
  final Map<String, String> _scopedKeys = {};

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
      _followed = true;
      _follow();
      return _target(at, ref);
    }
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
  /// too.
  DynamicScope _within(DynamicScope scope, Resource resource) {
    final added = [
      for (final name in _index.dynamicNamesOf(resource))
        if (dynamicTarget(name, scope) == null) (name, resource),
    ];
    if (added.isEmpty) return scope;
    return DynamicScope(
      [...scope.bound, ...added]..sort((a, b) => a.$1.compareTo(b.$1)),
      scopedKey,
    );
  }

  /// The key a schema's reading is kept by ([Node.scopedKey]): the location of
  /// the schema [at], and where it is [rescoped], what of the dynamic scope it
  /// is read in says what it reaches. So a schema is not read in a scope for
  /// each way to it. A resource has one key [enter]ed or not. A keyword that
  /// is a number (`maxContains`) is of the schema it was read in.
  String scopedKey(Node at) {
    if (!readsScope) return at.key;
    if (at.value is num) {
      final schema = at.parent;
      if (schema == null) return at.key;
      return '${at.key}${scopedKey(schema).substring(schema.key.length)}';
    }
    final node = enter(at);
    final alone = Node(
      node.file,
      node.pointer,
      node.value,
      node.base,
      _within(DynamicScope.none, (node.file.id, node.base)),
    );
    if ('${node.scope}' == '${alone.scope}') return node.key;
    return _scopedKeys['${node.key} ${node.scope} ${node.base}'] ??=
        switch (_apart(node, alone)) {
          null => node.key,
          final says => '${node.key} $says',
        };
  }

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
    for (final (named, resource) in scope.bound) {
      if (named == name) return _index.dynamicAnchor(resource, name);
    }
    return null;
  }

  /// Whether a `$dynamicRef` in the schema [node], or in one that its
  /// references reach, reaches another schema in the dynamic scope [node] is
  /// read in than read from the document: then it is a schema of its own
  /// there.
  bool rescoped(Node node) => scopedKey(node) != node.key;

  /// Whether the schemas at [one] and [other], alike as written and in one
  /// resource, reach the same by their references in the dynamic scope each
  /// is read in.
  bool reachSame(Node one, Node other) =>
      !readsScope ||
      '${one.scope}' == '${other.scope}' ||
      _apart(one, other) == null;

  /// What of the dynamic scope of [one] says that it reaches another schema
  /// than [other], alike as written and in one resource, by the same
  /// references; `null` where it reaches the same.
  String? _apart(Node one, Node other) {
    while (true) {
      final read = _files.length;
      final names = _contested(one, other);
      final differ = _differ(one, other, names, read);
      if (differ != null) return differ ? _said(one, names) : null;
    }
  }

  /// What the dynamic scope of [node] says of [names], of all where `null`.
  static String _said(Node node, Set<String>? names) => [
    for (final bound in node.scope.bound)
      if (names == null || names.contains(bound.$1)) bound,
  ].join(' ');

  /// Whether a `$dynamicRef` reached from [one] and from [other] by the same
  /// references reaches two schemas: [names] are those of the scopes that can
  /// tell, `null` where that is not known yet. `null` where a file was read
  /// for it, past the [read] ones, which may tell.
  bool? _differ(Node one, Node other, Set<String>? names, int read) {
    final seen = <String>{};
    final pending = [(one, other, false)];
    while (pending.isNotEmpty) {
      final (a, b, named) = pending.removeLast();
      final (x, y) = (enter(a), enter(b));
      final (inX, inY) = (_said(x, names), _said(y, names));
      // In one scope, all that it reaches is one.
      if (inX == inY || !seen.add('${x.key} ${y.key} $inX $inY')) continue;
      for (final keyword in _refKeywords) {
        final toX = _reachedBy(x, keyword, reading: true);
        final toY = _reachedBy(y, keyword, reading: true);
        if (toX?.key != toY?.key) return true;
        if (toX != null && toY != null) pending.add((toX, toY, false));
      }
      if (_files.length != read) return null;
      for (final (key, names) in _keysIn(x, named)) {
        pending.add((x.child(key), y.child(key), names));
      }
    }
    return false;
  }

  static const _refKeywords = [r'$ref', r'$dynamicRef'];

  /// What the [keyword] of [node], a `$ref` or a `$dynamicRef`, reaches;
  /// `null` where there is none, and where it reaches nothing, which is an
  /// error where it is read, or, unless [reading], a file not read yet.
  Node? _reachedBy(Node node, String keyword, {required bool reading}) {
    final ref = node.map?[keyword];
    if (ref is! String) return null;
    try {
      if (!reading) _target(node, ref, reading: false);
      return keyword == r'$ref'
          ? locate(node, ref).node
          : dynamicReach(node, ref).node;
    } on GenerateError {
      return null;
    }
  }

  /// The names that `$dynamicRef`s in [one] and [other], or in what they may
  /// reach in their scopes, ask for, and several resources on the way have:
  /// the scope says which of them is reached. `null` where a reference leads
  /// to what is not read yet, or to nothing.
  Set<String>? _contested(Node one, Node other) {
    final owners = <String, Set<Resource>>{};
    final asked = <String>{};
    final pending = [(one, false), (other, false)];
    void join(Resource resource) {
      for (final name in _index.dynamicNamesOf(resource)) {
        if ((owners[name] ??= {}).add(resource) && asked.contains(name)) {
          pending.add((_index.dynamicAnchor(resource, name)!, false));
        }
      }
    }

    join(_document);
    for (final (_, resource) in [...one.scope.bound, ...other.scope.bound]) {
      join(resource);
    }
    final seen = <String>{};
    while (pending.isNotEmpty) {
      final (next, named) = pending.removeLast();
      final here = enter(next);
      if (!seen.add(here.key)) continue;
      join((here.file.id, here.base));
      for (final keyword in _refKeywords) {
        final ref = here.map?[keyword];
        if (ref is! String) continue;
        if (_reachedBy(here, keyword, reading: false) == null) return null;
        final found = locate(here, ref);
        pending.add((found.node, false));
        if (keyword == r'$dynamicRef' &&
            isDynamicAnchor(found) &&
            asked.add(found.fragment)) {
          for (final resource in owners[found.fragment] ?? const <Resource>{}) {
            pending.add((
              _index.dynamicAnchor(resource, found.fragment)!,
              false,
            ));
          }
        }
      }
      for (final (key, names) in _keysIn(here, named)) {
        pending.add((here.child(key), names));
      }
    }
    return {
      for (final name in asked)
        if (owners[name]!.length > 1) name,
    };
  }

  /// The keys of [node] that hold schemas, or objects or lists of them, each
  /// with whether the keys in its value are names: so they are in [node]
  /// where it is [named]. Not data, `$defs`, whose schemas only references
  /// reach, `contentSchema`, extensions, and `then` and `else` without `if`,
  /// which are not read; a keyword igata does not know is among the keys.
  static List<(String, bool)> _keysIn(Node node, bool named) => [
    for (var i = 0; i < (node.list?.length ?? 0); i++) ('$i', false),
    for (final key in node.map?.keys ?? const <String>[])
      if (named ||
          !(dataKeywords.contains(key) ||
              key == r'$defs' ||
              key == 'contentSchema' ||
              key.startsWith('x-') ||
              (key == 'then' || key == 'else') && !node.map!.containsKey('if')))
        (key, !named && nameKeywords.contains(key)),
  ];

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
    _followed = true;
    _follow();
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
