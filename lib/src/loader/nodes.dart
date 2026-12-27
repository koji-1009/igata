/// The values of a document by where they are: its version and where it is
/// read from, the files read, the nodes in them, and what a reference
/// reaches.
library;

import 'pointer.dart';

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
final class SourceFile(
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

/// A schema resource: the id of the file it is in ([SourceFile.id]) and its
/// URI, which another file may declare too.
typedef Resource = (String file, Uri uri);

/// The dynamic scope a schema is read in, as far as a `$dynamicRef` can tell.
final class const DynamicScope(
  /// The outermost resource that has a `$dynamicAnchor` of each name, sorted
  /// by name. A name the document's own resource has is left out: a
  /// `$dynamicRef` reaches that one whatever the scope is.
  final List<(String name, Resource resource)> bound,

  /// The [Node.scopedKey] of a node in it.
  final String Function(Node node) keyOf,
) {
  /// The scope of what is in no resource with a `$dynamicAnchor` but the
  /// document.
  static const none = DynamicScope([], _keyOf);

  static String _keyOf(Node node) => node.key;

  @override
  String toString() => bound.join(' ');
}

/// A value of the document at a location.
final class Node {
  /// Creates a node.
  new(
    this.file,
    String pointer,
    this.value,
    this.base, [
    this.scope = DynamicScope.none,
  ]) : _pointer = pointer,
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

  /// The node it was reached from as a member ([child]), or `null`.
  Node? get parent => _parent;

  /// Its value.
  final Object? value;

  /// The base URI its `$ref`s resolve against (the file, or an `$id`).
  final Uri base;

  /// What `$dynamicRef` reads of the schema resources it is reached through,
  /// JSON Schema's dynamic scope.
  final DynamicScope scope;

  /// The location to report: `#/a/b`, or `other.yaml#/a/b`.
  String get at => '${file.label}$pointer';

  /// A key identifying the location (file and pointer).
  String get key => keyOf(file, pointer);

  /// A key identifying the schema: its [key], and what of the [scope] it is
  /// read in makes it another than read from the document.
  String get scopedKey => scope.keyOf(this);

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

/// Whether [x] and [y] are the same schemas ([Node.scopedKey]), in any order:
/// both `null`, or as many, each of [x] among [y].
bool sameNodes(List<Node>? x, List<Node>? y) {
  if (x == null || y == null) return x == null && y == null;
  return x.length == y.length &&
      x.every((n) => y.any((o) => o.scopedKey == n.scopedKey));
}

/// What a reference reaches: the node, read where it is (its base URI, and
/// the dynamic scope with the resource it is in), and what names it.
final class const Located(
  /// The node.
  final Node node,

  /// The resource the reference names (an anchor's, for a plain name).
  final Uri resource,

  /// The fragment the reference has: a JSON Pointer, a plain name, or `''`.
  final String fragment,
) {
  /// What tells it from others: its file, as two may declare one URI, and its
  /// absolute URI (`https://example.com/tree#node`).
  String get key => '${node.file.id} $resource#$fragment';
}
