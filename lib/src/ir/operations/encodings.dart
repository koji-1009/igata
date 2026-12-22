/// How a form's or multipart body's properties and parts are sent, as a
/// Media Type Object's Encoding Objects say.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../values.dart';
import 'fields.dart';
import 'operation_ir.dart';

/// The media types a 3.2 multipart [media]'s `prefixEncoding` names by
/// position (`null` where an entry names none) and its `itemEncoding`
/// names for the parts past them, each where it is one media type, not a
/// range or a list ([_partType]); `encoding` beside either is an error,
/// as OpenAPI says it must not be present.
(List<String?>, String?) positionalTypes(Node media) {
  final prefix = media.member('prefixEncoding');
  final item = media.member('itemEncoding');
  if (prefix == null && item == null) return (const [], null);
  if (media.member('encoding') case final encoding?) {
    throw GenerateError(
      encoding.at,
      'encoding must not be beside prefixEncoding or itemEncoding',
    );
  }
  Node object(Node v) => v.map != null
      ? v
      : throw GenerateError(v.at, 'an encoding must be an object');
  final entries = switch (prefix) {
    null => const <String?>[],
    Node(:final list?) => [
      for (var i = 0; i < list.length; i++)
        _partType(object(prefix.child('$i'))),
    ],
    _ => throw GenerateError(prefix.at, 'prefixEncoding must be an array'),
  };
  return (entries, item == null ? null : _partType(object(item)));
}

/// The `name` of [disposition], a `Content-Disposition` value of the type
/// `form-data` (`form-data; name="a"`, a quoted string's `\"` a `"`); `null`
/// where it is of another type or names none.
String? formDataName(String disposition) {
  final semicolon = disposition.indexOf(';');
  final type = semicolon < 0
      ? disposition
      : disposition.substring(0, semicolon);
  if (type.trim().toLowerCase() != 'form-data') return null;
  final match = _nameParameter.firstMatch(disposition);
  if (match == null) return null;
  return match[1]?.replaceAllMapped(_quotedPair, (m) => m[1]!) ?? match[2];
}

/// A `name` parameter: a quoted string, or a token.
final _nameParameter = RegExp(
  r';\s*name\s*=\s*(?:"((?:[^"\\]|\\.)*)"|([^;\s]+))',
  caseSensitive: false,
);

/// A quoted string's escaped character.
final _quotedPair = RegExp(r'\\(.)');

/// The media type an Encoding Object [v]'s `contentType` names, where it
/// is one, not a range (`image/*`) or a list (`image/png, image/gif`).
String? _partType(Node v) {
  final type = field<String>(v, 'contentType', 'a string');
  if (type == null) return null;
  final types = type.split(',');
  if (!types.every(isMediaType)) {
    throw GenerateError(v.child('contentType').at, 'not a list of media types');
  }
  return types.length == 1 && !essence(type).contains('*') ? type.trim() : null;
}

/// The encoding objects of [media], by property.
Map<String, Node> encodingsOf(Node media) {
  final encoding = media.member('encoding');
  final e = encoding?.map;
  if (e == null) return const {};
  return {
    for (final key in e.keys)
      key: switch (encoding!.child(key)) {
        final v when v.map != null => v,
        final v => throw GenerateError(v.at, 'an encoding must be an object'),
      },
  };
}

/// The style of each property of [media], a form or multipart/form-data
/// body, whose Encoding Object states `style`, `explode` or
/// `allowReserved`, the others by default. Any other property has none: it
/// is encoded by its media type.
Map<String, FieldEncoding> stylesOf(Node media) {
  final out = <String, FieldEncoding>{};
  for (final MapEntry(:key, value: v) in encodingsOf(media).entries) {
    if (v.member('style') == null &&
        v.member('explode') == null &&
        v.member('allowReserved') == null) {
      continue;
    }
    final style = field<String>(v, 'style', 'a string') ?? 'form';
    final explode = field<bool>(v, 'explode', 'a boolean') ?? style == 'form';
    out[key] = (style, explode, boolean(v, 'allowReserved'));
  }
  return out;
}

/// The media type of each multipart property's parts, where its encoding
/// names one: not a range (`image/*`) or a list (`image/png, image/gif`).
Map<String, String> partTypesOf(Node media) => {
  for (final MapEntry(:key, value: v) in encodingsOf(media).entries)
    key: ?_partType(v),
};
