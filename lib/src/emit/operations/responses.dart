/// What an operation reads of a response: the variant of its status, its
/// content, whether it is read as a stream, and its headers.
library;

import '../../ir/nominal_ir.dart';
import '../../ir/operations/operation_ir.dart';
import '../../ir/values.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'shapes.dart';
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
      return 'igataReadText(response)';
    case MediaKind.multipart when media.type is StreamType:
      final item = (media.type as StreamType).item!;
      final shape = _constant(Shape.of(item, codec));
      if (media.partHeaders.isEmpty) {
        return _readItems(
          codec,
          item,
          'igataPartStream(response, item: $shape)',
        );
      }
      // Each item a record of its value and its headers.
      final fields = [
        'value: ${codec.decode(item, 'part.value', r'$path')}',
        for (final p in media.partHeaders)
          '${p.name}: ${p.header.required ? 'igataRequiredItemHeader' : 'igataItemHeader'}(response, part.headers, ${dartString(p.header.header)}, path, (text) => ${readHeader(codec, p.header)})',
      ];
      return 'igataItems(response, igataParts(response, item: $shape), '
          '(part, path) => (${fields.join(', ')}))';
    case MediaKind.form || MediaKind.multipart:
      // A form is its fields, never null.
      final type = media.type.throughAliases;
      final read = media.kind == MediaKind.form && type is! AnyType
          ? type.nonNull
          : media.type;
      return 'igataDecodeBody(response, () => '
          '${codec.decode(read, _readFields(codec, media), r'\$')})';
    case MediaKind.binary:
      return 'response.body';
  }
}

/// An expression for the JSON-like value of a form or multipart response
/// of [media]: a multipart array's items by position (3.2), else its fields
/// by name, each read by the shape of its field or position, in the style
/// its encoding states.
String _readFields(Codec codec, MediaIR media) {
  final shape = Shape.of(media.type, codec);
  if (media.prefixTypes != null) {
    // A list, or a tuple's class.
    final array = shape as ArrayShape;
    final arguments = [
      'response',
      if (array.prefix.isNotEmpty)
        'prefix: const [${array.prefix.map((s) => s.code).join(', ')}]',
      'rest: ${_constant(array.rest)}',
    ];
    return 'igataPartItems(${arguments.join(', ')})';
  }
  // `Object?`, or a union of an object and other values, is its fields as
  // any value is.
  final object = switch (shape) {
    final ObjectShape object => object,
    _ => ObjectShape(const {}, shape),
  };
  final arguments = [
    'response',
    if (object.fields.isNotEmpty)
      'fields: const {${[for (final MapEntry(:key, :value) in object.fields.entries) '${dartString(key)}: ${value.code}'].join(', ')}}',
    'other: ${_constant(object.other)}',
    if (media.encoding.isNotEmpty)
      'styles: const {${[for (final MapEntry(key: name, value: (style, explode, _)) in media.encoding.entries) '${dartString(name)}: (${dartString(style)}, $explode)'].join(', ')}}',
  ];
  final reader = media.kind == MediaKind.form
      ? 'igataFormFields'
      : 'igataPartFields';
  return '$reader(${arguments.join(', ')})';
}

/// [shape]'s expression as a constant: an object's or array's record
/// `const`.
String _constant(Shape shape) => switch (shape) {
  ObjectShape() || ArrayShape() => 'const ${shape.code}',
  _ => shape.code,
};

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
      '${op.resultName} decodeResponse(IgataRawResponse response) {',
      () => _dispatch(w, op, construct, '${op.unexpectedName}(response)'),
    );
  if (op.responses.any((r) => r.media.any(streamed))) {
    w
      ..line()
      ..line('@override')
      ..block(
        'bool readsStream(IgataRawResponse response) {',
        () => _dispatch(w, op, streams, 'false'),
      );
  }
  for (final r in op.responses) {
    if (r.dataType == null || r.media.length == 1) continue;
    w
      ..line()
      ..block(
        'static ${codec.typeName(r.dataType!)} _read${r.variant}(IgataRawResponse response) {',
        () {
          String read(MediaIR m) {
            final data = _readMedia(codec, m);
            final variant = r.variants[m];
            return variant == null ? data : '${variant.name}($data)';
          }

          w.line("final contentType = response.contentType ?? '';");
          for (final m in r.media) {
            w.line(
              'if (igataMediaMatches(${dartString(m.mediaType)}, contentType)) '
              'return ${read(m)};',
            );
          }
          w.line('return ${read(r.media.first)};');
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
          // Its values hold commas, and each is sent in a header of its own.
          lines: h.header.toLowerCase() == 'set-cookie',
          decode: h.percentEncoded,
        );
  if (json == 'text' && h.type.nonNull == const PrimType(Prim.string)) {
    return 'text';
  }
  return codec.decode(h.type, json, r'\$');
}

/// An expression for the JSON value that a header's [text] (an expression)
/// writes in the `simple` style, for [type] to decode: an array is its
/// parts (its [lines], where those are the header's values), an object its
/// keys and values (its `key=value` parts where [explode]), each read by its
/// type, and an array or object that is a [part] of one is its JSON text. A
/// union's value, an enum's of values of several types and `Object?`'s are
/// the text.
String _headerJson(
  DartType type,
  String text, {
  bool explode = false,
  bool lines = false,
  bool part = false,
  bool decode = false,
}) {
  final t = resolved(type);
  // Where the text is percent-encoded (3.0, 3.1), each part is decoded once
  // it is split, and a whole text that is not split is decoded.
  final whole = decode ? 'igataHeaderDecode($text)' : text;
  final split = [
    if (lines) ', lines: true',
    if (decode) ', decode: true',
  ].join();
  String scalar(String kind) => "igataHeaderScalar($whole, '$kind')";
  final parts = 'igataHeaderParts($text$split)';
  final fields =
      "igataHeaderFields($text${explode ? ', explode: true' : ''}$split)";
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
      return '[for (final p in $parts) '
          '${_headerJson(item, 'p', part: true)}]';
    case RefType(decl: TupleDecl(:final items)):
      final arms = [
        for (final (i, item) in items.indexed)
          '$i => ${_headerJson(item, 'p', part: true)}',
        '_ => p',
      ];
      return '[for (final (i, p) in $parts.indexed) '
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
