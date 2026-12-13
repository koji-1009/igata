/// The fields of the OpenAPI objects operations are made of, read as they
/// must be written: `$ref`s followed, kinds checked, located errors.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../values.dart';

/// The object [node] is, an OpenAPI object ([what]) or a `$ref` to one,
/// followed through every `$ref`.
Node deref(Document document, Node node, String what) {
  var current = node;
  final seen = <String>{};
  while (true) {
    final m = current.map;
    if (m == null) throw GenerateError(current.at, '$what must be an object');
    final ref = m[r'$ref'];
    if (ref is! String) return current;
    if (!seen.add(current.key)) {
      throw GenerateError(current.at, r'the $ref refers to itself');
    }
    current = document.resolve(current, ref);
  }
}

/// The `description` next to a `$ref` (3.1, 3.2), which replaces the
/// referenced one's.
String? refDescription(Document document, Node node) {
  if (!document.version.isJsonSchema) return null;
  final m = node.map;
  if (m == null || m[r'$ref'] == null) return null;
  final d = m['description'];
  return d is String ? d : null;
}

/// The boolean [key] of [owner]; `false` where it is absent.
bool boolean(Node owner, String key) =>
    field<bool>(owner, key, 'a boolean') ?? false;

/// The value of [key] in [owner] where it is a [T] ([kind]), `null` where
/// it is absent; an error where it is of another kind.
T? field<T extends Object>(Node owner, String key, String kind) {
  final v = owner.map?[key];
  if (v == null) return null;
  if (v is! T) throw GenerateError(owner.child(key).at, '$key must be $kind');
  return v;
}

/// The `content` of the Request Body Object [body], which it must have.
Node bodyContent(Node body) {
  final content = body.member('content');
  if (content == null) {
    throw GenerateError(body.at, 'a request body must have content');
  }
  return content;
}

/// Throws where the key [mediaType] of [content] is not a media type.
void checkMediaType(Node content, String mediaType) {
  if (!isMediaType(mediaType)) {
    throw GenerateError(content.child(mediaType).at, 'not a media type');
  }
}

/// The `schema` of [owner], a parameter or header ([what]), or else the
/// media type and Media Type Object of its `content`, which must have
/// exactly one; it must have one of the two.
(Node?, (String, Node)?) schemaOrContent(
  Document document,
  Node owner,
  String what,
) {
  final schema = owner.member('schema');
  final content = owner.member('content');
  if (schema == null && content == null) {
    throw GenerateError(owner.at, '$what must have schema or content');
  }
  if (schema != null) return (schema, null);
  final c = content!.map;
  if (c == null) throw GenerateError(content.at, 'content must be an object');
  if (c.length != 1) {
    throw GenerateError(
      content.at,
      "$what's content must have exactly one media type",
    );
  }
  final mediaType = c.keys.single;
  checkMediaType(content, mediaType);
  return (
    null,
    (mediaType, deref(document, content.child(mediaType), 'a media type')),
  );
}
