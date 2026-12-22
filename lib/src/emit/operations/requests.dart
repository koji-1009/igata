/// What an operation sends: its path's segments, its query, its headers,
/// cookies and body as an `IgataRawRequest`, and the documentation of its
/// `contentType`.
library;

import 'dart:convert';

import '../../ir/nominal_ir.dart';
import '../../ir/operations/operation_ir.dart';
import '../../ir/values.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'types.dart';

/// The documentation of an operation's `contentType`, for [body].
String contentTypeDoc(BodyIR body) {
  String choices(List<MediaIR> group) {
    final sent = group.first.defaultType;
    return '${group.map((m) => '`${m.mediaType}`').join(', ')}; '
        '${sent == null ? 'it must be given' : 'left out, `$sent`'}.';
  }

  if (body.variants.isEmpty) {
    return 'The media type to send [body] as, one of its media types or one '
        'a range of them covers: ${choices(body.groups.single)}';
  }
  const intro =
      "The media type to send [body] as, one of its variant's media types or "
      'one a range of them covers:';
  return [
    intro,
    for (var i = 0; i < body.variants.length; i++)
      '- [${body.variants[i].name}]: ${choices(body.groups[i])}',
  ].join('\n');
}

/// Percent-encodes, from its UTF-8 bytes, what a path's text must not hold
/// as it is.
String _encodePathText(String text) {
  final out = StringBuffer();
  for (final byte in utf8.encode(text)) {
    final c = String.fromCharCode(byte);
    out.write(
      _pathCharacter.hasMatch(c)
          ? c
          : '%${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}',
    );
  }
  return out.toString();
}

/// A character a path's segment holds as it is.
final _pathCharacter = RegExp(r"[A-Za-z0-9\-._~!$&'()*+,;=:@%]");

String _named(Map<String, Object> args) => [
  for (final entry in args.entries)
    ', ${entry.key}: ${entry.value is String ? dartString(entry.value as String) : entry.value}',
].join();

/// Writes [op]'s `pathSegments`.
void writePathSegments(CodeWriter w, Codec codec, OperationIR op) {
  // Split the parts into segments at '/'.
  final segments = <List<PathPart>>[[]];
  for (final part in op.pathParts) {
    if (part.param != null) {
      segments.last.add(part);
      continue;
    }
    final pieces = part.text.split('/');
    for (var i = 0; i < pieces.length; i++) {
      if (i > 0) segments.add([]);
      if (pieces[i].isNotEmpty) segments.last.add(PathPart(pieces[i]));
    }
  }
  final exprs = <String>[];
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    if (segment.isEmpty) {
      // Before the first `/` is no segment; an empty one after it is kept
      // (a trailing `/`).
      if (i > 0) exprs.add("''");
      continue;
    }
    final parts = <String>[];
    for (final part in segment) {
      final param = part.param;
      if (param == null) {
        parts.add(dartStringBody(_encodePathText(part.text)));
        continue;
      }
      final args = <String, Object>{
        if (param.style != 'simple') 'style': param.style,
        if (param.explode) 'explode': 'true',
        if (param.allowReserved) 'allowReserved': 'true',
      };
      final named = _named(args).replaceAll("'true'", 'true');
      parts.add(
        '\${igataPathParameter(${dartString(param.json)}, '
        '${codec.encode(param.type, param.name)}$named)}',
      );
    }
    // A segment with a parameter is checked whole: `""`, `.` and `..` would
    // reach another path. The first parameter in it names it.
    final first = [for (final p in segment) ?p.param].firstOrNull;
    if (first == null) {
      exprs.add("'${parts.join()}'");
      continue;
    }
    final text = segment.length == 1
        ? parts.single.substring(2, parts.single.length - 1)
        : "'${parts.join()}'";
    exprs.add(
      'igataPathSegment(${dartString(first.json)}, $text, '
      '${codec.encode(first.type, first.name)})',
    );
  }
  w
    ..line('@override')
    ..line('List<String> get pathSegments => [${exprs.join(', ')}];');
}

/// Writes [op]'s `_query`: the path's query, then its query parameters.
void writeQuery(CodeWriter w, Codec codec, OperationIR op) {
  final query = [
    for (final p in op.params)
      if (p.location == ParamIn.query || p.location == ParamIn.querystring) p,
  ];
  // The path's query first.
  final fixed = [
    for (final (name, value) in op.pathQuery)
      '(${dartString(name)}, ${dartString(value)})',
  ].join(', ');
  if (query.isEmpty) {
    w.line('List<(String, String)> get _query => const [$fixed];');
    return;
  }
  w.block('List<(String, String)> get _query {', () {
    w.line('final query = <(String, String)>[$fixed];');
    for (final p in query) {
      final value = codec.encode(p.type, qualified(p.name, const {'query'}));
      final form = p.form;
      if (form != null && p.location == ParamIn.querystring) {
        // The query string is the form.
        w.block('if ($value case final Map<String, Object?> fields) {', () {
          _formFields(w, 'query', form);
        });
        continue;
      }
      if (form != null) {
        _formValue(w, value, form, (text) {
          w.line('igataQueryParameter(query, ${dartString(p.json)}, $text);');
        });
        continue;
      }
      if (p.location == ParamIn.querystring) {
        w.block(
          'if ($value case final String text when text.isNotEmpty) {',
          () {
            w.block("for (final pair in text.split('&')) {", () {
              w
                ..line("final i = pair.indexOf('=');")
                ..line(
                  'query.add(i < 0 ? (pair, \'\') : '
                  '(pair.substring(0, i), pair.substring(i + 1)));',
                );
            });
          },
        );
        continue;
      }
      final args = <String, Object>{
        if (p.style != 'form') 'style': p.style,
        if (!p.explode) 'explode': 'false',
        if (p.allowReserved) 'allowReserved': 'true',
      };
      final named = _named(args)
          .replaceAll("'false'", 'false')
          .replaceAll("'true'", 'true');
      w.line(
        'igataQueryParameter(query, ${dartString(p.json)}, $value$named);',
      );
    }
    w.line('return query;');
  });
}

/// Writes [op]'s `toRawRequest`: its headers, cookies and body.
void writeToRawRequest(CodeWriter w, Codec codec, OperationIR op) {
  w
    ..line('@override')
    ..block('IgataRawRequest toRawRequest(Uri? baseUrl) {', () {
      final cookies = [
        for (final p in op.params)
          if (p.location == ParamIn.cookie) p,
      ];
      final body = op.body;
      // Whether the body may be sent as a stream: binary content or a
      // multipart body may be one, and a JSON sequence or events are one.
      final streams =
          body != null &&
          body.groups.any(
            (g) => switch (g.first.kind) {
              MediaKind.binary ||
              MediaKind.multipart ||
              MediaKind.jsonLines ||
              MediaKind.jsonSeq ||
              MediaKind.events => true,
              _ => false,
            },
          );
      // Whether a response may be read as a stream.
      final streamedResponse = op.responses.any((r) => r.media.any(streamed));
      // What the block declares, which a parameter's name refers to instead
      // of the parameter (`body` is no parameter's name).
      final locals = {
        'baseUrl',
        'headers',
        if (cookies.isNotEmpty) 'cookies',
        if (streams) 'bodyStream',
        if (body != null && body.required && body.variants.isEmpty)
          ...switch (body.groups.single.first.kind) {
            MediaKind.form => const ['pairs'],
            MediaKind.multipart => const ['parts', 'content', 'type'],
            _ => const <String>[],
          },
      };
      w.line('final headers = <String, String>{};');
      final accept = <String>{
        for (final r in op.responses)
          for (final m in r.media) essence(m.mediaType),
      };
      if (accept.isNotEmpty) {
        w.line("headers['accept'] = ${dartString(accept.join(', '))};");
      }
      for (final p in op.params) {
        if (p.location != ParamIn.header) continue;
        final value = codec.encode(p.type, qualified(p.name, locals));
        final header = 'headers[${dartString(p.json.toLowerCase())}]';
        if (p.form case final form?) {
          _formValue(w, value, form, (text) => w.line('$header = $text;'));
          continue;
        }
        final how = [
          if (p.explode) ', explode: true',
          if (p.percentEncoded) ', encode: true',
        ].join();
        w.line(
          'if (igataHeaderParameter($value$how) case final value?) '
          '$header = value;',
        );
      }
      if (cookies.isNotEmpty) {
        w.line('final cookies = <String>[];');
        for (final p in cookies) {
          final value = codec.encode(p.type, qualified(p.name, locals));
          if (p.form case final form?) {
            _formValue(w, value, form, (text) {
              w.line(
                'igataCookieParameter(cookies, ${dartString(p.json)}, $text);',
              );
            });
            continue;
          }
          final how = [
            if (p.style == 'cookie') ", style: 'cookie'",
            if (!p.explode) ', explode: false',
            if (p.allowReserved) ', allowReserved: true',
          ].join();
          w.line(
            'igataCookieParameter(cookies, ${dartString(p.json)}, $value$how);',
          );
        }
        w.line(
          "if (cookies.isNotEmpty) headers['cookie'] = cookies.join('; ');",
        );
      }
      // A body that admits no value is sent by no call that can be made: an
      // optional one is never there.
      final sent =
          body != null &&
          (body.required ||
              body.variants.isNotEmpty ||
              body.type.nonNull.throughAliases is! NeverType);
      if (body != null && sent) {
        codec.usesBytes = true;
        w.line('Uint8List? body;');
        if (streams) w.line('Stream<List<int>>? bodyStream;');
        void encodeAll(String value, DartType type) {
          if (body.variants.isEmpty) {
            _encodeBody(w, codec, body, body.groups.single, value, type);
            return;
          }
          w.block('switch ($value) {', () {
            for (var i = 0; i < body.variants.length; i++) {
              final group = body.groups[i];
              w.line('case ${body.variants[i].name}(value: final value):');
              w.indent(
                () => _encodeBody(
                  w,
                  codec,
                  body,
                  group,
                  'value',
                  group.first.type,
                ),
              );
            }
          });
        }

        if (body.required) {
          encodeAll('this.body', body.type);
        } else {
          w.block('if (this.body case final value?) {', () {
            encodeAll('value', body.type.nonNull);
          });
        }
      }
      w.block('return IgataRawRequest(', () {
        final base = op.servers.isEmpty ? 'baseUrl' : 'server';
        w
          ..line('method: method,')
          ..line(
            'url: joinApiUri($base, pathSegments, igataQueryString(_query)),',
          )
          ..line('headers: headers,');
        if (sent) w.line('body: body,');
        if (sent && streams) w.line('bodyStream: bodyStream,');
        if (streamedResponse) w.line('streamResponse: true,');
      }, ');');
    });
}

/// Writes the statements that set `body` and its content type from [value],
/// of [type], sent as one of [group], media types of [body] of one kind:
/// the first, or the one the call names where it names one.
void _encodeBody(
  CodeWriter w,
  Codec codec,
  BodyIR body,
  List<MediaIR> group,
  String value,
  DartType type,
) {
  final media = group.first;
  // No local of `toRawRequest` is named `contentType`, nor any parameter.
  final contentType = body.named
      ? 'igataContentType(contentType, '
            'const [${group.map((m) => dartString(m.mediaType)).join(', ')}], '
            '${switch (media.defaultType) {
              final sent? => dartString(sent),
              null => 'null',
            }})'
      : dartString(media.mediaType);
  switch (media.kind) {
    case MediaKind.json:
      w.line('body = igataJsonBody(${codec.encode(type, value)});');
      w.line("headers['content-type'] = $contentType;");
    case MediaKind.jsonLines || MediaKind.jsonSeq:
      final records = media.kind == MediaKind.jsonSeq ? ', records: true' : '';
      w.line(
        'bodyStream = igataJsonItemsBody($value, '
        '(item) => ${codec.encode((type as StreamType).item!, 'item')}'
        '$records);',
      );
      w.line("headers['content-type'] = $contentType;");
    case MediaKind.text:
      w.line('body = igataTextBody($value);');
      w.line("headers['content-type'] = $contentType;");
    // Events as the HTML standard reads them, from their objects.
    case MediaKind.events:
      final item = (type as StreamType).item;
      final json = item == null ? 'item.toJson()' : codec.encode(item, 'item');
      w.line('bodyStream = igataEventsBody($value, (item) => $json);');
      w.line("headers['content-type'] = $contentType;");
    case MediaKind.binary:
      w.line("headers['content-type'] = $contentType;");
      w.line('(body, bodyStream) = igataBinaryBody($value, headers);');
    case MediaKind.form:
      w.line('final pairs = <(String, String)>[];');
      final json = codec.encode(type, value);
      w.block('if ($json case final Map<String, Object?> fields) {', () {
        _formFields(w, 'pairs', media.encoding);
      });
      w
        ..line('body = igataFormBody(pairs);')
        ..line("headers['content-type'] = $contentType;");
    case MediaKind.multipart when media.prefixTypes != null:
      String text(String? type) => type == null ? 'null' : dartString(type);
      final prefix = media.prefixTypes!;
      final positions =
          '${prefix.isEmpty ? '' : ', prefix: const [${prefix.map(text).join(', ')}]'}'
          '${media.itemType == null ? '' : ', rest: ${text(media.itemType)}'}'
          '${media.prefixNames.isEmpty ? '' : ', names: const [${media.prefixNames.map(text).join(', ')}]'}'
          '${media.itemName == null ? '' : ', restName: ${text(media.itemName)}'}';
      if (media.type case StreamType(:final item?)) {
        // An itemSchema's: its items as they come, each with its headers.
        final headers = media.partHeaders.isEmpty
            ? 'const <IgataPartHeader>[]'
            : _partHeaderList(codec, media.partHeaders, item: true);
        final json = codec.encode(
          item,
          media.partHeaders.isEmpty ? 'item' : 'item.value',
        );
        w.line(
          'final (content, type) = igataMultipartStream($contentType, '
          '$value.map((item) => ($json, $headers))$positions);',
        );
      } else {
        final headers = _partHeaderArguments(codec, media);
        final items =
            'igataMultipartItems(${codec.encode(type, value)}$positions)';
        w
          ..line(
            'final parts = '
            '${headers.isEmpty ? items : 'igataPartHeaders($items$headers)'};',
          )
          ..line(
            'final (content, type) = igataMultipartBody($contentType, parts);',
          );
      }
      w
        ..line("headers['content-type'] = type;")
        ..line('(body, bodyStream) = igataBinaryBody(content, headers);');
    case MediaKind.multipart:
      w.line('final parts = <IgataMultipartPart>[];');
      final json = codec.encode(type, value);
      final types = media.partTypes.entries
          .map((e) => '${dartString(e.key)}: ${dartString(e.value)}')
          .join(', ');
      w.block('if ($json case final Map<String, Object?> fields) {', () {
        w.block(
          'for (final MapEntry(:key, value: field) in fields.entries) {',
          () {
            if (media.encoding.isNotEmpty) {
              final styles = [
                for (final MapEntry(:key, value: (style, explode, _))
                    in media.encoding.entries)
                  '${dartString(key)}: (${dartString(style)}, $explode)',
              ].join(', ');
              w.block('if (const <String, (String, bool)>{$styles}[key] '
                  'case (final style, final explode)) {', () {
                w
                  ..line(
                    'igataMultipartStyled(parts, key, field, '
                    'style: style, explode: explode);',
                  )
                  ..line('continue;');
              });
            }
            w.line(
              types.isEmpty
                  ? 'igataMultipartField(parts, key, field);'
                  : 'igataMultipartField(parts, key, field, contentType: '
                        'const <String, String>{$types}[key]);',
            );
          },
        );
      });
      final headers = _partHeaderArguments(codec, media);
      w
        ..line(
          'final (content, type) = igataMultipartBody($contentType, '
          '${headers.isEmpty ? 'parts' : 'igataPartHeaders(parts$headers)'});',
        )
        ..line("headers['content-type'] = type;")
        ..line('(body, bodyStream) = igataBinaryBody(content, headers);');
  }
}

/// An expression for the text of [h], a part's header, whose value is
/// [value], of [type]: its `content`'s as the call passes it, else its
/// value in the `simple` style.
String _partHeaderText(Codec codec, HeaderIR h, String value, DartType type) {
  if (h.media != null) return value;
  final how = [
    if (h.explode) ', explode: true',
    if (h.percentEncoded) ', encode: true',
  ].join();
  return 'igataHeaderParameter(${codec.encode(type, value)}$how)';
}

/// What `toRawRequest` declares where a body is encoded, which a field of
/// the operation's name is read past.
const _bodyLocals = {
  'baseUrl', 'headers', 'cookies', 'body', 'bodyStream', 'pairs', 'parts', //
  'content', 'type', 'value', 'fields', 'key', 'field', 'item', 'i',
};

/// An expression for the list of [headers] as the runtime's `IgataPartHeader`s:
/// fields of the operation, a value for every part or one for each; or,
/// where [item], fields of a stream's item, its record.
String _partHeaderList(
  Codec codec,
  List<PartHeaderIR> headers, {
  bool item = false,
}) {
  String text(PartHeaderIR p) {
    if (item) {
      return '(_) => '
          '${_partHeaderText(codec, p.header, 'item.${p.name}', p.valueType)}';
    }
    final field = qualified(p.name, _bodyLocals);
    if (!p.each) {
      return '(_) => '
          '${_partHeaderText(codec, p.header, field, p.fieldType)}';
    }
    final list = '$field${p.fieldType.nullable ? '?' : ''}';
    return '(i) => ${_partHeaderText(codec, p.header, '$list.elementAtOrNull(i)', p.valueType.asNullable)}';
  }

  final entries = [
    for (final p in headers)
      'IgataPartHeader(${dartString(p.header.header)}, ${text(p)}${p.header.required ? ', required: true' : ''})',
  ];
  return '[${entries.join(', ')}]';
}

/// The arguments of `igataPartHeaders` for the headers of [media]'s parts,
/// fields of the operation: by name, or by position and past them.
String _partHeaderArguments(Codec codec, MediaIR media) {
  final named = <String, List<PartHeaderIR>>{};
  final prefix = <int, List<PartHeaderIR>>{};
  final rest = <PartHeaderIR>[];
  for (final p in media.partHeaders) {
    switch ((p.property, p.position)) {
      case (final property?, _):
        (named[property] ??= []).add(p);
      case (_, final position?):
        (prefix[position] ??= []).add(p);
      default:
        rest.add(p);
    }
  }
  final positions = media.prefixTypes?.length ?? 0;
  return [
    if (named.isNotEmpty)
      ', named: {${named.entries.map((e) => '${dartString(e.key)}: ${_partHeaderList(codec, e.value)}').join(', ')}}',
    // The rest's start where there are headers past the prefix too.
    if (positions > 0 && (prefix.isNotEmpty || rest.isNotEmpty))
      ', prefix: [${[for (var i = 0; i < positions; i++) _partHeaderList(codec, prefix[i] ?? const [])].join(', ')}]',
    if (rest.isNotEmpty) ', rest: ${_partHeaderList(codec, rest)}',
  ].join();
}

/// Writes the loop that adds the members of `fields`, a form's object, to
/// the pairs [into]: one [encoding] gives a style as a query parameter of
/// it, an object without one as its JSON, and an array as its items.
void _formFields(
  CodeWriter w,
  String into,
  Map<String, FieldEncoding> encoding,
) {
  w.block('for (final MapEntry(:key, value: field) in fields.entries) {', () {
    if (encoding.isNotEmpty) {
      final styles = [
        for (final MapEntry(:key, value: (style, explode, allowReserved))
            in encoding.entries)
          '${dartString(key)}: (${dartString(style)}, $explode, $allowReserved)',
      ].join(', ');
      w.block('if (const <String, (String, bool, bool)>{$styles}[key] '
          'case (final style, final explode, final allowReserved)) {', () {
        w
          ..line(
            'igataQueryParameter($into, key, field, style: style, '
            'explode: explode, allowReserved: allowReserved);',
          )
          ..line('continue;');
      });
    }
    w.line(
      'igataQueryParameter($into, key, '
      'field is Map<String, Object?> ? igataScalar(field) : field);',
    );
  });
}

/// Writes the statements that serialize [value], a parameter's object, as
/// a form, then [use] with an expression for the form's text (where the
/// parameter is given).
void _formValue(
  CodeWriter w,
  String value,
  Map<String, FieldEncoding> encoding,
  void Function(String text) use,
) {
  w.block('if ($value case final Map<String, Object?> fields) {', () {
    w.line('final form = <(String, String)>[];');
    _formFields(w, 'form', encoding);
    use('igataQueryString(form)');
  });
}
