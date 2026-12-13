/// What an operation's responses are, read from the document: which it
/// has, which have content, and the one type of their media types.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../nominal_ir.dart';
import 'fields.dart';
import 'operation_ir.dart';

/// The codes HTTP sends without content (RFC 9110).
const bodiless = ['204', '205', '304'];

/// Whether the response [node] has content: a media type.
bool hasContent(Document document, Node node) {
  final content = deref(document, node, 'a response').member('content');
  if (content == null) return false;
  final m = content.map;
  if (m == null) throw GenerateError(content.at, 'content must be an object');
  return m.isNotEmpty;
}

/// The `responses` of [op], or `null` where it has none (which 3.0
/// requires).
Node? responsesOf(Document document, Node op) {
  final rs = op.member('responses');
  if (rs == null) {
    if (!document.version.isJsonSchema) {
      document.diagnostics.warn(
        op.at,
        'OpenAPI 3.0 requires responses; none is typed',
      );
    }
    return null;
  }
  final m = rs.map;
  if (m == null) throw GenerateError(rs.at, 'responses must be an object');
  if (m.keys.every((k) => k.startsWith('x-'))) {
    document.diagnostics.warn(
      rs.at,
      'OpenAPI requires at least one response code in responses; none is '
      'typed',
    );
  }
  return rs;
}

/// The one type of [media], the media types of [content], or `Object?`
/// where theirs differ, which is noted in [diagnostics]: the type of
/// [what].
DartType oneType(
  Diagnostics diagnostics,
  List<MediaIR> media,
  Node content,
  String what,
) {
  final first = media.first.type;
  if (media.every((x) => x.type == first)) return first;
  diagnostics.info(
    content.at,
    'its media types are of different types, so $what is Object?',
  );
  return const AnyType();
}
