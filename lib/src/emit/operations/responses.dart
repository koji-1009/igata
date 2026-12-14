/// What an operation reads of a response: the variant of its status, its
/// content, whether it is read as a stream, and its headers.
library;

import '../../ir/nominal_ir.dart';
import '../../ir/operations/operation_ir.dart';
import '../../ir/values.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'types.dart';

/// A status code (`200`) and a range of them (`2XX`).
final _statusCode = RegExp(r'^\d{3}$');
final _statusRange = RegExp(r'^[1-5]XX$', caseSensitive: false);

/// An expression for the data of a response with [media].
String _readMedia(Codec codec, MediaIR media) {
  switch (media.kind) {
    case MediaKind.json:
      final type = media.type;
      if (type is AnyType && type.nullable) return 'igataReadJson(response)';
      return 'igataDecodeBody(response, () => '
          '${codec.decode(type, 'igataReadJson(response)', r'\$')})';
    case MediaKind.jsonLines || MediaKind.jsonSeq:
      final records = media.kind == MediaKind.jsonSeq ? ', records: true' : '';
      return _readItems(
        codec,
        (media.type as StreamType).item!,
        'igataJsonItems(response$records)',
      );
    case MediaKind.events:
      final item = (media.type as StreamType).item;
      if (item == null) return 'igataEvents(response)';
      // An event as OpenAPI models it, an object.
      return _readItems(
        codec,
        item,
        'igataEvents(response).map((event) => event.toJson())',
      );
    case MediaKind.text:
    case MediaKind.form:
      return 'igataReadText(response)';
    case MediaKind.multipart:
      return 'igataDecodeBody(response, () => '
          '${codec.decode(media.type, _readParts(media), r'\$')})';
    case MediaKind.binary:
      return 'response.body';
  }
}

/// An expression for the JSON-like value of a multipart response of
/// [media]: its items by position where it is an array (3.2), else its
/// fields by name, each part read as its field's or position's type says.
String _readParts(MediaIR media) {
  final type = resolved(media.type);
  // An array is a list, or a tuple's class, whose items past its own are
  // none.
  if (media.prefixTypes != null) {
    final arguments = [
      'response',
      if (type case RefType(decl: TupleDecl(:final items)))
        'prefix: const [${[for (final item in items) "'${_Reading.of(item)}'"].join(', ')}]'
      else
        "rest: '${_Reading.of((type as ListType).item)}'",
    ];
    return 'igataPartItems(${arguments.join(', ')})';
  }
  final (fields, other) = _fieldsOf(type);
  final arguments = [
    'response',
    if (fields.isNotEmpty)
      'fields: const {${[for (final MapEntry(:key, :value) in fields.entries) "${dartString(key)}: '$value'"].join(', ')}}',
    "other: '$other'",
  ];
  return 'igataPartFields(${arguments.join(', ')})';
}

/// How each field of a multipart body of [type] is read, by name, and the
/// fields it does not name: a union's field as any of its members that name
/// it reads it.
(Map<String, _Reading>, _Reading) _fieldsOf(DartType type) {
  switch (resolved(type)) {
    case RefType(decl: ClassDecl(:final fields, :final additional)):
      return (
        {for (final f in fields) f.json: _Reading.field(f.type)},
        _Reading.field(additional ?? const AnyType()),
      );
    case MapType(:final value):
      return (const {}, _Reading.field(value));
    case RefType(decl: UnionDecl(:final variants)):
      final members = [for (final v in variants) _fieldsOf(v.type)];
      final names = {for (final (fields, _) in members) ...fields.keys};
      return (
        {
          for (final name in names)
            name: _Reading.combine([
              for (final (fields, _) in members) ?fields[name],
            ]),
        },
        _Reading.combine([for (final (_, other) in members) other]),
      );
    default:
      return (const {}, _Reading.of(const AnyType()));
  }
}

/// How a part is read: by what its type holds (a string, another JSON
/// value, binary content), and whether its field is a list, whose items
/// are parts of one name.
final class _Reading(
  final bool string,
  final bool other,
  final bool bytes, {
  final bool list = false,
}) {
  /// How a part of [type] is read.
  factory of(DartType type) => _holds(type);

  /// How the parts of a field of [type] are read: a list's items each a
  /// part.
  factory field(DartType type) => switch (resolved(type)) {
    ListType(:final item) => _Reading.of(item).asList,
    _ => _Reading.of(type),
  };

  /// What any of [readings] reads, a list where each is.
  factory combine(List<_Reading> readings) => _Reading(
    readings.any((r) => r.string),
    readings.any((r) => r.other),
    readings.any((r) => r.bytes),
    list: readings.every((r) => r.list),
  );

  /// This, of a list's items.
  _Reading get asList => _Reading(string, other, bytes, list: true);

  /// The runtime's name of it (`igataPartFields`): `bytes`, `text`, `json`
  /// or `any`, `[]` after it for a list.
  String get kind {
    final kinds = [string, other, bytes].where((k) => k).length;
    return kinds > 1
        ? 'any'
        : bytes
        ? 'bytes'
        : string
        ? 'text'
        : 'json';
  }

  @override
  String toString() => list ? '$kind[]' : kind;
}

/// What a value of [type] may be: `null` is another JSON value. (A union
/// that is its own member, which no Dart type says, is an error before.)
_Reading _holds(DartType type) {
  final r = switch (resolved(type)) {
    AnyType() => _Reading(true, true, true),
    PrimType(prim: Prim.string) => _Reading(true, false, false),
    BytesType() => _Reading(false, false, true),
    RefType(decl: EnumDecl(:final valueType)) => _Reading(
      valueType == 'String' || valueType == 'Object',
      valueType != 'String',
      false,
    ),
    RefType(decl: UnionDecl(:final variants)) => _Reading.combine([
      for (final v in variants) _holds(v.type),
    ]),
    _ => _Reading(false, true, false),
  };
  return type.throughAliases.nullable ? _Reading(r.string, true, r.bytes) : r;
}

/// An expression for [items], an expression for a stream of JSON values of
/// `response`, each decoded as [item].
String _readItems(Codec codec, DartType item, String items) {
  if (item is AnyType && item.nullable) return items;
  return 'igataItems(response, $items, (json, path) => '
      '${codec.decode(item, 'json', r'$path')})';
}

/// Writes the statements that return [result] for the response of the
/// status `response.statusCode` (of its code, or else its range, or else
/// `default`), or [unexpected] where the operation lists none. A status or
/// range is left out where what follows returns the same.
void _dispatch(
  CodeWriter w,
  OperationIR op,
  String Function(ResponseIR r) result,
  String unexpected,
) {
  final results = {for (final r in op.responses) r: result(r)};
  final fallback = [
    for (final r in op.responses)
      if (r.status == 'default') results[r]!,
  ];
  final last = fallback.isEmpty ? unexpected : fallback.first;
  final ranges = [
    for (final r in op.responses)
      if (_statusRange.hasMatch(r.status) && results[r] != last) r,
  ];
  // What [status] gets where its code is not listed.
  String otherwise(int status) {
    for (final r in ranges) {
      if (r.status[0] == '${status ~/ 100}') return results[r]!;
    }
    return last;
  }

  final exact = [
    for (final r in op.responses)
      if (_statusCode.hasMatch(r.status) &&
          results[r] != otherwise(int.parse(r.status)))
        r,
  ];
  final bodiless = [
    for (final status in op.unexpectedBodiless)
      if (otherwise(status) != unexpected) status,
  ];
  if (exact.isNotEmpty || bodiless.isNotEmpty) {
    w.block('switch (response.statusCode) {', () {
      for (final r in exact) {
        w.line('case ${int.parse(r.status)}:');
        w.line('  return ${results[r]};');
      }
      if (bodiless.isNotEmpty) {
        w.line('case ${bodiless.join(' || ')}:');
        w.line('  return $unexpected;');
      }
    });
  }
  for (final r in ranges) {
    final digit = r.status[0];
    w.line('if (response.statusCode ~/ 100 == $digit) return ${results[r]};');
  }
  w.line('return $last;');
}

/// Writes [op]'s `decodeResponse`, its `readsStream` where a response may
/// be read as a stream, and a reader for each response of several media
/// types.
void writeDecodeResponse(CodeWriter w, Codec codec, OperationIR op) {
  String construct(ResponseIR r) {
    if (r.dataType == null) return '${r.variant}(response)';
    if (r.media.length == 1) {
      return '${r.variant}(response, ${_readMedia(codec, r.media.single)})';
    }
    return '${r.variant}(response, _read${r.variant}(response))';
  }

  // Whether the media type the response is read as is a stream.
  String streams(ResponseIR r) {
    final count = r.media.where(streamed).length;
    if (count == 0) return 'false';
    if (count == r.media.length) return 'true';
    final media = [
      for (final m in r.media) '(${dartString(m.mediaType)}, ${streamed(m)})',
    ];
    return 'igataReadsStream(response, const [${media.join(', ')}])';
  }

  w
    ..line('@override')
    ..block(
      '${op.resultName} decodeResponse(RawResponse response) {',
      () => _dispatch(w, op, construct, '${op.unexpectedName}(response)'),
    );
  if (op.responses.any((r) => r.media.any(streamed))) {
    w
      ..line()
      ..line('@override')
      ..block(
        'bool readsStream(RawResponse response) {',
        () => _dispatch(w, op, streams, 'false'),
      );
  }
  for (final r in op.responses) {
    if (r.dataType == null || r.media.length == 1) continue;
    w
      ..line()
      ..block(
        'static ${codec.typeName(r.dataType!)} _read${r.variant}(RawResponse response) {',
        () {
          w.line("final contentType = response.contentType ?? '';");
          for (final m in r.media) {
            w.line(
              'if (igataMediaMatches(${dartString(m.mediaType)}, contentType)) '
              'return ${_readMedia(codec, m)};',
            );
          }
          w.line('return ${_readMedia(codec, r.media.first)};');
        },
      );
  }
}

/// An expression for the value of the header [h] from its `text`.
String readHeader(Codec codec, HeaderIR h) {
  final json = h.asJson
      ? "igataHeaderScalar(text, 'json')"
      : _headerJson(
          h.type,
          'text',
          explode: h.explode,
          decode: h.percentEncoded,
        );
  if (json == 'text' && h.type.nonNull == const PrimType(Prim.string)) {
    return 'text';
  }
  return codec.decode(h.type, json, r'\$');
}

/// An expression for the JSON value that a header's [text] (an expression)
/// writes in the `simple` style, for [type] to decode: an array is its
/// parts, an object its keys and values (its `key=value` parts where
/// [explode]), each read by its type, and an array or object that is a
/// [part] of one is its JSON text. A union's value, an enum's of values of
/// several types and `Object?`'s are the text.
String _headerJson(
  DartType type,
  String text, {
  bool explode = false,
  bool part = false,
  bool decode = false,
}) {
  final t = resolved(type);
  // Where the text is percent-encoded (3.0, 3.1), each part is decoded once
  // it is split, and a whole text that is not split is decoded.
  final whole = decode ? 'igataHeaderDecode($text)' : text;
  final decoded = decode ? ', decode: true' : '';
  String scalar(String kind) => "igataHeaderScalar($whole, '$kind')";
  final fields =
      "igataHeaderFields($text${explode ? ', explode: true' : ''}$decoded)";
  switch (t) {
    case ListType() || MapType() || RefType(decl: TupleDecl() || ClassDecl())
        when part:
      return scalar('json');
    case PrimType(prim: Prim.string):
      return whole;
    case PrimType(prim: Prim.boolean):
      return scalar('boolean');
    case PrimType():
      return scalar('number');
    case RefType(decl: EnumDecl(:final valueType)):
      return switch (valueType) {
        'int' || 'num' => scalar('number'),
        'bool' => scalar('boolean'),
        _ => whole,
      };
    case ListType(:final item):
      return '[for (final p in igataHeaderParts($text$decoded)) '
          '${_headerJson(item, 'p', part: true)}]';
    case RefType(decl: TupleDecl(:final items)):
      final arms = [
        for (final (i, item) in items.indexed)
          '$i => ${_headerJson(item, 'p', part: true)}',
        '_ => p',
      ];
      return '[for (final (i, p) in igataHeaderParts($text$decoded).indexed) '
          'switch (i) { ${arms.join(', ')} }]';
    case MapType(:final value):
      return '{for (final MapEntry(key: k, value: v) in $fields.entries) '
          'k: ${_headerJson(value, 'v', part: true)}}';
    case RefType(decl: ClassDecl(fields: final properties, :final additional)):
      final arms = [
        for (final f in properties)
          '${dartString(f.json)} => ${_headerJson(f.type, 'v', part: true)}',
        '_ => ${additional == null ? 'v' : _headerJson(additional, 'v', part: true)}',
      ];
      return '{for (final MapEntry(key: k, value: v) in $fields.entries) '
          'k: switch (k) { ${arms.join(', ')} }}';
    default:
      return whole;
  }
}
