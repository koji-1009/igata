/// The operations library: one class per operation, its sealed result,
/// the schema's base class, the extension and the servers.
library;

import 'dart:convert';

import '../ir/nominal_ir.dart';
import '../ir/operations.dart';
import '../ir/semantics_ir.dart';
import '../ir/values.dart';
import 'code_writer.dart';
import 'codec.dart';

/// The operations library's source.
String emitOperations({
  required List<OperationIR> operations,
  List<HookIR> hooks = const [],
  required List<ServerIR> servers,
  required String name,
  required String clientImport,
  required String modelsImport,
  required List<String> header,
}) {
  final codec = Codec(inModels: false);
  final body = CodeWriter();
  final schema = '${name}Schema';
  final base = '${name}OperationBase';
  body
    ..line()
    ..line('/// The operations of the API, as one type: [${name}Client] sends')
    ..line("/// this API's operations and no other's.")
    ..line('typedef $schema = $base<Object?>;')
    ..line()
    ..line(
      operations.isEmpty
          ? '/// The client of the API.'
          : '/// The client of the API: [${name}Operations] are its methods.',
    )
    ..line('typedef ${name}Client = IgataClient<$schema>;')
    ..line()
    ..line('/// An operation of the API, with the result [R].')
    ..block(
      'sealed class $base<R> implements ApiOperation<$schema, R> {',
      () => body
        // The runtime this code is written against: another one fails here.
        ..line('const $base() : assert(igataRuntimeVersion1 == 1);')
        ..line()
        ..line('@override')
        ..line('bool readsStream(RawResponse response) => false;'),
    );
  for (final op in operations) {
    body.line();
    _operation(body, codec, op, schema, base);
    body.line();
    _result(body, codec, op);
    if (op.servers.isNotEmpty) {
      body
        ..line()
        ..line(
          '/// The servers of `${op.method} ${op.path}`: it is sent to its '
          '`server`, in place of',
        )
        ..line("/// the client's base URL.");
      _servers(body, op.servers, op.serversName);
    }
    for (final hook in hooks) {
      if (hook.callback?.$2 != op) continue;
      body.line();
      _hook(body, codec, hook);
    }
  }
  if (operations.isNotEmpty) {
    body.line();
    _extension(body, codec, operations, name, schema);
  }
  for (final hook in hooks) {
    if (hook.callback != null) continue;
    body.line();
    _hook(body, codec, hook);
  }
  if (servers.isNotEmpty) {
    body
      ..line()
      ..line("/// The API description's servers.");
    _servers(body, servers, '${name}Servers');
  }
  codec.writeHelpers(body);
  final out = CodeWriter();
  header.forEach(out.line);
  // A required value that admits none makes an operation or hook no call
  // can make: the code that reads it is never run.
  if (_unmakeable(operations, hooks)) {
    out.line('// ignore_for_file: dead_code, receiver_of_type_never');
  }
  out.line();
  if (codec.usesBytes) out.line("import 'dart:typed_data';");
  if (codec.usesBytes) out.line();
  out.line('import ${dartString(clientImport)};');
  if (_usesModels(operations, hooks)) {
    out.line('import ${dartString(modelsImport)};');
  }
  return (out..append(body)).toString();
}

/// Whether a type of [operations] or [hooks] is declared in the models.
bool _usesModels(List<OperationIR> operations, List<HookIR> hooks) {
  bool declared(DartType? type) => switch (type) {
    RefType() => true,
    ListType(:final item) => declared(item),
    StreamType(:final item) => declared(item),
    MapType(:final value) => declared(value),
    _ => false,
  };
  bool media(List<MediaIR> media) => media.any((m) => declared(m.type));
  bool body(BodyIR? body) =>
      body != null && (declared(body.type) || media(body.media));
  return operations.any(
        (op) =>
            op.params.any((p) => declared(p.type)) ||
            body(op.body) ||
            op.responses.any(
              (r) =>
                  declared(r.dataType) ||
                  media(r.media) ||
                  r.headers.any((h) => declared(h.type)),
            ),
      ) ||
      hooks.any(
        (hook) =>
            hook.params.any((p) => declared(p.type)) ||
            (hook.body != null &&
                (declared(hook.body!.type) || media(hook.body!.media))) ||
            hook.responses.any(
              (r) => body(r.body) || r.headers.any((h) => declared(h.type)),
            ),
      );
}

void _operation(
  CodeWriter w,
  Codec codec,
  OperationIR op,
  String schema,
  String base,
) {
  final r = op.resultName;
  final kind = op.safe ? 'QueryOperation' : 'MutationOperation';
  w
    ..doc(op.doc, ['`${op.method} ${op.path}`'])
    ..deprecated(op.doc);
  final body = op.body;
  // Each field: its name, Dart type (none for `server`, a `Uri`), whether
  // it is required, and its documentation.
  final fields = <(String, DartType?, bool, Doc)>[
    if (op.servers.isNotEmpty)
      (
        'server',
        null,
        true,
        Doc(
          description:
              "Where the operation is sent, in place of the client's base "
              'URL: one of [${op.serversName}], or another URL that serves '
              'it.',
        ),
      ),
    for (final p in op.params) (p.name, p.type, p.required, p.doc),
    if (body != null) ...[
      ('body', body.type, body.required, body.doc),
      if (body.named)
        (
          'contentType',
          const PrimType(Prim.string, nullable: true),
          false,
          Doc(description: _contentTypeDoc(body)),
        ),
    ],
  ];
  w.block(
    'final class ${op.className} extends $base<$r> implements $kind<$schema, $r> {',
    () {
      w.line('/// Creates the operation.');
      if (fields.isEmpty) {
        w.line('const ${op.className}();');
      } else {
        w.block('const ${op.className}({', () {
          for (final (name, _, required, _) in fields) {
            w.line(required ? 'required this.$name,' : 'this.$name,');
          }
        }, '});');
      }
      for (final (name, type, _, doc) in fields) {
        w
          ..line()
          ..doc(doc)
          ..deprecated(doc)
          ..line('final ${type == null ? 'Uri' : codec.typeName(type)} $name;');
      }
      w
        ..line()
        ..line('@override')
        ..line('String get method => ${dartString(op.method)};')
        ..line();
      _pathSegments(w, codec, op);
      w.line();
      _query(w, codec, op);
      w
        ..line()
        ..line('@override')
        ..line(
          'Map<String, List<String>> get queryParametersAll => '
          'igataQueryParametersAll(_query);',
        )
        ..line()
        ..line('@override')
        ..block('String get canonicalKey {', () {
          w
            ..line('final query = igataQueryString(_query);')
            ..line(
              "return '\$method /\${pathSegments.join('/')}"
              "\${query.isEmpty ? '' : '?\$query'}';",
            );
        })
        ..line();
      _toRawRequest(w, codec, op);
      w.line();
      _decodeResponse(w, codec, op);
      // Equality.
      w
        ..line()
        ..line('@override');
      if (fields.isEmpty) {
        w
          ..line('bool operator ==(Object other) => other is ${op.className};')
          ..line()
          ..line('@override')
          ..line('int get hashCode => ${dartString(op.className)}.hashCode;');
      } else {
        w.line('bool operator ==(Object other) =>');
        w.indent(() {
          w
            ..line('identical(this, other) ||')
            ..line('other is ${op.className} &&');
          for (var i = 0; i < fields.length; i++) {
            final (name, type, _, _) = fields[i];
            final mine = qualified(name, const {'other'});
            w.line(
              '    ${type == null ? '$mine == other.$name' : codec.equals(type, mine, 'other.$name')}'
              '${i == fields.length - 1 ? ';' : ' &&'}',
            );
          }
        });
        final hashes = [
          for (final (name, type, _, _) in fields)
            type == null ? name : codec.hash(type, name),
        ];
        w
          ..line()
          ..line('@override')
          ..line('int get hashCode => Object.hashAll([${hashes.join(', ')}]);');
      }
      w
        ..line()
        ..line('@override')
        ..line(
          "String toString() => '${dartStringBody(op.className)}(\$canonicalKey)';",
        );
    },
  );
}

/// The documentation of an operation's `contentType`, for [body].
String _contentTypeDoc(BodyIR body) {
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
      '- [${body.variants[i]}]: ${choices(body.groups[i])}',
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

/// A status code (`200`) and a range of them (`2XX`).
final _statusCode = RegExp(r'^\d{3}$');
final _statusRange = RegExp(r'^[1-5]XX$', caseSensitive: false);

String _named(Map<String, Object> args) => [
  for (final entry in args.entries)
    ', ${entry.key}: ${entry.value is String ? dartString(entry.value as String) : entry.value}',
].join();

void _pathSegments(CodeWriter w, Codec codec, OperationIR op) {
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

void _query(CodeWriter w, Codec codec, OperationIR op) {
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

void _toRawRequest(CodeWriter w, Codec codec, OperationIR op) {
  w
    ..line('@override')
    ..block('RawRequest toRawRequest(Uri? baseUrl) {', () {
      final cookies = [
        for (final p in op.params)
          if (p.location == ParamIn.cookie) p,
      ];
      final body = op.body;
      // Whether the body may be sent as a stream: binary content or a
      // multipart body may be one, and a JSON sequence is one.
      final streams =
          body != null &&
          body.groups.any(
            (g) => switch (g.first.kind) {
              MediaKind.binary ||
              MediaKind.multipart ||
              MediaKind.jsonLines ||
              MediaKind.jsonSeq => true,
              _ => false,
            },
          );
      // Whether a response may be read as a stream.
      final streamed = op.responses.any((r) => r.media.any(_streamed));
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
          for (final m in r.media) m.mediaType.split(';').first.trim(),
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
              _aliased(body.type.nonNull) is! NeverType);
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
              w.line('case ${body.variants[i]}(value: final value):');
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
      w.block('return RawRequest(', () {
        final base = op.servers.isEmpty ? 'baseUrl' : 'server';
        w
          ..line('method: method,')
          ..line(
            'url: joinApiUri($base, pathSegments, igataQueryString(_query)),',
          )
          ..line('headers: headers,');
        if (sent) w.line('body: body,');
        if (sent && streams) w.line('bodyStream: bodyStream,');
        if (streamed) w.line('streamResponse: true,');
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
    // A request's events are text.
    case MediaKind.text || MediaKind.events:
      w.line('body = igataTextBody($value);');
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
      w
        ..line(
          'final parts = igataMultipartItems(${codec.encode(type, value)}'
          '${prefix.isEmpty ? '' : ', prefix: const [${prefix.map(text).join(', ')}]'}'
          '${media.itemType == null ? '' : ', rest: ${text(media.itemType)}'});',
        )
        ..line(
          'final (content, type) = igataMultipartBody($contentType, parts);',
        )
        ..line("headers['content-type'] = type;")
        ..line('(body, bodyStream) = igataBinaryBody(content, headers);');
    case MediaKind.multipart:
      w.line('final parts = <MultipartPart>[];');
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
      w
        ..line(
          'final (content, type) = igataMultipartBody($contentType, parts);',
        )
        ..line("headers['content-type'] = type;")
        ..line('(body, bodyStream) = igataBinaryBody(content, headers);');
  }
}

/// Writes the loop that adds the members of `fields`, a form's object, to
/// the pairs [into], each with the style, explode and allowReserved
/// [encoding] gives it (form, exploded, not kept, where it names none).
void _formFields(
  CodeWriter w,
  String into,
  Map<String, FieldEncoding> encoding,
) {
  w.block('for (final MapEntry(:key, value: field) in fields.entries) {', () {
    if (encoding.isEmpty) {
      w.line('igataQueryParameter($into, key, field);');
      return;
    }
    final entries = [
      for (final MapEntry(:key, value: (style, explode, allowReserved))
          in encoding.entries)
        '${dartString(key)}: (${dartString(style)}, $explode, $allowReserved)',
    ].join(', ');
    w
      ..line(
        'final (style, explode, allowReserved) = '
        'const <String, (String, bool, bool)>'
        "{$entries}[key] ?? ('form', true, false);",
      )
      ..line(
        'igataQueryParameter($into, key, field, style: style, '
        'explode: explode, allowReserved: allowReserved);',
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
    case MediaKind.multipart:
      return 'igataReadText(response)';
    case MediaKind.binary:
      return 'response.body';
  }
}

/// An expression for [items], an expression for a stream of JSON values of
/// `response`, each decoded as [item].
String _readItems(Codec codec, DartType item, String items) {
  if (item is AnyType && item.nullable) return items;
  return 'igataItems(response, $items, (json, path) => '
      '${codec.decode(item, 'json', r'$path')})';
}

/// Whether a response's content of [media] is read as a stream.
bool _streamed(MediaIR media) => media.type is StreamType;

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

void _decodeResponse(CodeWriter w, Codec codec, OperationIR op) {
  String construct(ResponseIR r) {
    if (r.dataType == null) return '${r.variant}(response)';
    if (r.media.length == 1) {
      return '${r.variant}(response, ${_readMedia(codec, r.media.single)})';
    }
    return '${r.variant}(response, _read${r.variant}(response))';
  }

  // Whether the media type the response is read as is a stream.
  String streams(ResponseIR r) {
    final streamed = r.media.where(_streamed).length;
    if (streamed == 0) return 'false';
    if (streamed == r.media.length) return 'true';
    final media = [
      for (final m in r.media) '(${dartString(m.mediaType)}, ${_streamed(m)})',
    ];
    return 'igataReadsStream(response, const [${media.join(', ')}])';
  }

  w
    ..line('@override')
    ..block(
      '${op.resultName} decodeResponse(RawResponse response) {',
      () => _dispatch(w, op, construct, '${op.unexpectedName}(response)'),
    );
  if (op.responses.any((r) => r.media.any(_streamed))) {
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
String _readHeader(Codec codec, HeaderIR h) {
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
  final t = _resolved(type);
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

/// The type of `dataOrThrow`; the type of `dataOrNull`, or `null` where the
/// result has none (`dataOrThrow` is `void`, `Never` or `Null`, or a typedef
/// of `Never` or `Null`); and whether
/// `dataOrThrow` is `void`.
(String, String?, bool) dataOrThrowType(Codec codec, OperationIR op) {
  final success = [
    for (final r in op.responses)
      if (r.isSuccess) r,
  ];
  if (success.isEmpty) return ('Never', null, false);
  final types = [
    for (final r in success)
      if (r.dataType != null) r.dataType!,
  ];
  if (types.isEmpty) return ('void', null, true);
  final first = types.first;
  final same = types.every((t) => t == first);
  final someEmpty = types.length < success.length;
  if (!same) return ('Object?', 'Object?', false);
  final type = codec.typeName(someEmpty ? first.asNullable : first);
  if (_aliased(first) is NeverType) return (type, null, false);
  return (type, codec.typeName(first.asNullable), false);
}

/// Whether a parameter or body of [operations] or [hooks] is required and
/// admits no value (`Never`).
bool _unmakeable(List<OperationIR> operations, List<HookIR> hooks) {
  bool none(DartType type) {
    final t = _aliased(type);
    return t is NeverType && !t.nullable;
  }

  return [
    for (final op in operations) ...[
      for (final p in op.params)
        if (p.required) p.type,
      if (op.body case final body? when body.required) body.type,
    ],
    for (final hook in hooks) ...[
      for (final p in hook.params)
        if (p.required) p.type,
      if (hook.body case final body? when body.required) body.type,
    ],
  ].any(none);
}

/// [type], or the type the typedefs it names stand for, nullable where one
/// of them is.
DartType _aliased(DartType type) {
  var t = type;
  var nullable = t.nullable;
  while (t is RefType && t.decl is AliasDecl) {
    t = (t.decl as AliasDecl).target;
    nullable = nullable || t.nullable;
  }
  return nullable ? t.asNullable : t;
}

void _result(CodeWriter w, Codec codec, OperationIR op) {
  final r = op.resultName;
  final other = op.otherName;
  final (dataType, orNull, isVoid) = dataOrThrowType(codec, op);
  final success = [
    for (final resp in op.responses)
      if (resp.isSuccess) resp,
  ];
  final throws = 'throw ApiStatusException<$other>(other)';
  // The arm of a documented 2xx variant: its data. A pattern variable of
  // `Null` would be `dynamic`, and one of `Never` would make the switch
  // dead code.
  String arm(ResponseIR s) {
    final data = s.dataType;
    if (data == null) return '${s.variant}() => null,';
    final resolved = _aliased(data);
    if (resolved is! NeverType) return '${s.variant}(:final data) => data,';
    if (resolved.nullable) return '${s.variant}() => null,';
    return 'final ${s.variant} result => result.data,';
  }

  final implemented = orNull == null
      ? 'ApiResult<$dataType>'
      : 'ApiDataResult<$dataType>';
  w
    ..line('/// The result of [${op.className}]: one variant per documented')
    ..line('/// status.')
    ..block('sealed class $r implements $implemented {', () {
      w
        ..line('const $r(this.response);')
        ..line()
        ..line('@override')
        ..line('final RawResponse response;')
        ..line()
        ..line('@override')
        ..line('int get status => response.statusCode;')
        ..line()
        ..line('/// The data of a documented 2xx response; throws')
        ..line('/// [ApiStatusException] of [$other] for any other.')
        ..line('@override');
      if (isVoid) {
        w.block('void get dataOrThrow {', () {
          w.line('if (this case final $other other) $throws;');
        });
      } else {
        w.block('$dataType get dataOrThrow => switch (this) {', () {
          success.map(arm).forEach(w.line);
          w.line('final $other other => $throws,');
        }, '};');
      }
      if (orNull != null) {
        w
          ..line()
          ..line('@override')
          ..block('$orNull get dataOrNull => switch (this) {', () {
            success.map(arm).forEach(w.line);
            w.line('$other() => null,');
          }, '};');
      }
    });
  w
    ..line()
    ..line('/// Every variant of [$r] but the documented 2xx ones: those')
    ..line('/// `dataOrThrow` throws for.')
    ..block('sealed class $other extends $r implements ApiOtherResult {', () {
      w.line('const $other(super.response);');
    });
  for (final resp in op.responses) {
    w
      ..line()
      ..doc(resp.doc, [
        '`${resp.status == 'default' ? 'default' : resp.status}`',
      ])
      ..block('final class ${resp.variant} extends '
          '${resp.isSuccess ? r : other} {', () {
        final data = resp.dataType;
        if (data == null) {
          w.line('const ${resp.variant}(super.response);');
        } else {
          w
            ..line('const ${resp.variant}(super.response, this.data);')
            ..line()
            ..line('/// The content.')
            ..line('final ${codec.typeName(data)} data;');
        }
        for (final h in resp.headers) {
          final type = codec.typeName(h.required ? h.type : h.type.asNullable);
          final read = h.required ? 'igataRequiredHeader' : 'igataHeader';
          w
            ..line()
            ..doc(h.doc, ['`${h.header}`'])
            ..deprecated(h.doc)
            ..line(
              '$type get ${h.name} => '
              '$read<${codec.typeName(h.type)}>(response, '
              '${dartString(h.header)}, (text) => ${_readHeader(codec, h)});',
            );
        }
        w
          ..line()
          ..line('@override')
          ..line(
            "String toString() => '${dartStringBody(resp.variant)}(\$status)';",
          );
      });
  }
  if (op.unexpectedName.isNotEmpty) {
    w.line();
    if (!op.hasDefault) {
      w.line('/// A status the API description does not document.');
    }
    final bodiless = op.unexpectedBodiless;
    if (bodiless.isNotEmpty) {
      final codes = bodiless.length == 1
          ? '${bodiless.single}'
          : '${bodiless.take(bodiless.length - 1).join(', ')} or '
                '${bodiless.last}';
      if (!op.hasDefault) w.line('///');
      w
        ..line('/// A $codes status, which HTTP sends without the content the')
        ..line('/// API description documents for it.');
    }
    w.block('final class ${op.unexpectedName} extends $other {', () {
      w
        ..line('const ${op.unexpectedName}(super.response);')
        ..line()
        ..line('@override')
        ..line(
          "String toString() => '${dartStringBody(op.unexpectedName)}(\$status)';",
        );
    });
  }
}

void _extension(
  CodeWriter w,
  Codec codec,
  List<OperationIR> operations,
  String name,
  String schema,
) {
  w
    ..line("/// The API's operations as methods of its client.")
    ..block('extension ${name}Operations on ${name}Client {', () {
      for (var i = 0; i < operations.length; i++) {
        final op = operations[i];
        if (i > 0) w.line();
        w
          ..doc(op.doc, ['`${op.method} ${op.path}`'])
          ..deprecated(op.doc);
        final fields = [
          if (op.servers.isNotEmpty) ('server', 'Uri', true),
          for (final p in op.params)
            (p.name, codec.typeName(p.type), p.required),
          if (op.body case final body?) ...[
            ('body', codec.typeName(body.type), body.required),
            if (body.named) ('contentType', 'String?', false),
          ],
        ];
        if (fields.isEmpty) {
          w.line(
            'Future<${op.resultName}> ${op.member}() => '
            'send(const ${op.className}());',
          );
          continue;
        }
        w.block('Future<${op.resultName}> ${op.member}({', () {
          for (final (n, t, required) in fields) {
            w.line(required ? 'required $t $n,' : '$t $n,');
          }
        }, '}) =>');
        w.indent(() {
          w.line(
            'send(${op.className}(${fields.map((f) => '${f.$1}: ${f.$1}').join(', ')}));',
          );
        });
      }
    });
}

/// Writes [className], a function for each of [servers].
void _servers(CodeWriter w, List<ServerIR> servers, String className) {
  w.block('abstract final class $className {', () {
    for (var i = 0; i < servers.length; i++) {
      final s = servers[i];
      if (i > 0) w.line();
      w.doc(Doc(description: s.description), ['`${s.url}`']);
      final names = {
        for (final (raw, dart, _, _) in s.variables) dartStringBody(raw): dart,
      };
      final body = dartStringBody(s.url);
      // Each variable the URL names is one of the server's.
      final url = body.replaceAllMapped(
        serverVariable,
        (m) => interpolated(names[m[1]]!, body.substring(m.end)),
      );
      if (s.variables.isEmpty) {
        w.line("static Uri ${s.name}() => Uri.parse('$url');");
        continue;
      }
      w.block('static Uri ${s.name}({', () {
        for (final (_, dart, d, _) in s.variables) {
          w.line(
            d == null
                ? 'required String $dart,'
                : 'String $dart = ${dartString(d)},',
          );
        }
      }, '}) {');
      w.indent(() {
        for (final (raw, dart, _, values) in s.variables) {
          if (values == null) continue;
          w.line(
            'if (!const <String>[${values.map(dartString).join(', ')}].contains($dart)) '
            'throw ArgumentError.value($dart, ${dartString(raw)}, '
            "'not one of the server variable\\'s values');",
          );
        }
        w.line("return Uri.parse('$url');");
      });
      w.line('}');
    }
  });
}

/// Writes a webhook or callback: the class of its request, which
/// `fromRawRequest` reads, and the sealed class of its responses, whose
/// variants `toRawResponse` writes.
void _hook(CodeWriter w, Codec codec, HookIR hook) {
  final c = hook.className;
  final body = hook.body;
  // Each field: its name, Dart type, whether it is required, and its
  // documentation.
  final fields = <(String, DartType, bool, Doc)>[
    for (final p in hook.params) (p.name, p.type, p.required, p.doc),
    if (body != null) ('body', body.type, body.required, body.doc),
  ];
  w
    ..doc(hook.doc, ['`${hook.method} ${hook.target}`'])
    ..deprecated(hook.doc)
    ..block('final class $c {', () {
      w.line('/// Creates the request.');
      if (fields.isEmpty) {
        w.line('const $c();');
      } else {
        w.block('const $c({', () {
          for (final (name, _, required, _) in fields) {
            w.line(required ? 'required this.$name,' : 'this.$name,');
          }
        }, '});');
      }
      w
        ..line()
        ..line('/// The request the API sent, [request], read as the API')
        ..line('/// description says.')
        ..line('///')
        ..line(
          '/// Throws [RequestParameterException] for a parameter it cannot',
        )
        ..line('/// read, and [RequestBodyException] for a body.');
      _fromRawRequest(w, codec, hook);
      for (final (name, type, _, doc) in fields) {
        w
          ..line()
          ..doc(doc)
          ..deprecated(doc)
          ..line('final ${codec.typeName(type)} $name;');
      }
      if (body != null && _readsOf(codec, body).length > 1) {
        final type = _receivedType(body);
        w
          ..line()
          ..block(
            'static ${codec.typeName(type)} _readBody(RawRequest request) {',
            () {
              w.line(
                "final contentType = request.headers['content-type'] ?? '';",
              );
              for (final m in body.media) {
                w.line(
                  'if (igataMediaMatches(${dartString(m.mediaType)}, contentType)) '
                  'return ${_readRequestMedia(codec, m)};',
                );
              }
              w.line('return ${_readRequestMedia(codec, body.media.first)};');
            },
          );
      }
      _equality(w, codec, c, [
        for (final (name, type, _, _) in fields) (name, type),
      ]);
      w
        ..line()
        ..line('@override')
        ..line(
          'String toString() => '
          "'${dartStringBody('$c(${hook.method} ${hook.target})')}';",
        );
    });
  w
    ..line()
    ..line('/// The responses of [$c]: one variant per documented status.')
    ..block('sealed class ${hook.responseName} {', () {
      w
        ..line('const ${hook.responseName}();')
        ..line()
        ..line('/// The status code.')
        ..line('int get statusCode;')
        ..line()
        ..line('/// The response, as the receiver sends it.')
        ..line('RawResponse toRawResponse();');
    });
  for (final r in hook.responses) {
    w.line();
    _hookResponse(w, codec, hook, r);
  }
}

/// The type [body]'s media types are read as: theirs, or `Object?` where
/// they differ.
DartType _receivedType(ReceivedBodyIR body) {
  final first = body.media.first.type;
  return body.media.every((m) => m.type == first) ? first : const AnyType();
}

/// Writes `fromRawRequest` of [hook]'s class.
void _fromRawRequest(CodeWriter w, Codec codec, HookIR hook) {
  final c = hook.className;
  final params = hook.params;
  final args = [
    for (final p in params) '${p.name}: ${_readParam(codec, p, params)}',
    if (hook.body case final body?)
      'body: ${body.required ? _readReceived(codec, body) : 'igataHasBody(request) ? ${_readReceived(codec, body)} : null'}',
  ];
  if (args.isEmpty) {
    w.line('factory $c.fromRawRequest(RawRequest request) => const $c();');
    return;
  }
  w.block('factory $c.fromRawRequest(RawRequest request) {', () {
    if (params.any(
      (p) =>
          p.location == ParamIn.query ||
          (p.location == ParamIn.querystring && p.form != null),
    )) {
      w.line('final query = igataFormPairs(request.url.query);');
    }
    if (params.any((p) => p.location == ParamIn.cookie && !_rawCookie(p))) {
      w.line('final cookies = igataCookiePairs(request);');
    }
    if (params.any(_rawCookie)) {
      w.line('final rawCookies = igataCookiePairs(request, raw: true);');
    }
    w.block('return $c(', () {
      for (final a in args) {
        w.line('$a,');
      }
    }, ');');
  });
}

/// Whether [p] is a cookie of the `cookie` style, read as it is sent, with
/// no percent-decoding.
bool _rawCookie(ParamIR p) =>
    p.location == ParamIn.cookie && p.style == 'cookie';

/// An expression for the body of `request`, [body]: as each of its media
/// types reads it, where they read it alike, or else by `_readBody`.
String _readReceived(Codec codec, ReceivedBodyIR body) {
  final reads = _readsOf(codec, body);
  return reads.length == 1 ? reads.single : '_readBody(request)';
}

/// The expressions [body]'s media types read it with.
Set<String> _readsOf(Codec codec, ReceivedBodyIR body) => {
  for (final m in body.media) _readRequestMedia(codec, m),
};

/// An expression for the body of `request` read as [media].
String _readRequestMedia(Codec codec, MediaIR media) {
  final type = media.type;
  String decode(String json) =>
      'igataRequestDecode(request, () => ${codec.decode(type, json, r'\$')})';
  switch (media.kind) {
    case MediaKind.json:
      if (type is AnyType && type.nullable) return 'igataRequestJson(request)';
      return decode('igataRequestJson(request)');
    case MediaKind.jsonLines || MediaKind.jsonSeq:
      final records = media.kind == MediaKind.jsonSeq ? ', records: true' : '';
      final items = 'igataRequestJsonItems(request$records)';
      final item = (type as StreamType).item!;
      if (item is AnyType && item.nullable) return items;
      return 'igataRequestItems(request, $items, (json, path) => '
          '${codec.decode(item, 'json', r'$path')})';
    // A request's events are text.
    case MediaKind.text || MediaKind.events:
      return 'igataRequestText(request)';
    case MediaKind.binary:
      return 'igataRequestBytes(request)';
    case MediaKind.form:
      const pairs = 'igataFormPairs(igataRequestText(request))';
      return decode(
        _formJson(
          type,
          _formObject(type, pairs, media.encoding),
          media.encoding,
        ),
      );
    case MediaKind.multipart when media.prefixTypes != null:
      return decode(_partJson(type, 'igataRequestParts(request)'));
    case MediaKind.multipart:
      const parts = 'igataRequestMultipart(request)';
      if (_styledParts(type, media.encoding) case (final styled, final keys)?) {
        // The styled fields' texts read as a form's fields are.
        final (arms, otherwise) = _merged(
          _objects(type)!,
          (key, t) => keys.contains(key)
              ? _textJson(
                  t,
                  'x',
                  media.encoding[key]!.$1 == 'deepObject'
                      ? _Level.deep
                      : _Level.param,
                )
              : 'x',
          'x',
        );
        return decode(
          _textMap(
            'igataStyledParts($parts, $styled, '
            '(rest) => ${_partsJson(type, 'rest')})',
            arms,
            otherwise,
          ),
        );
      }
      return decode(_partsJson(type, parts));
  }
}

/// The arguments of `igataStyledParts` for a multipart body of [type]
/// whose fields [encoding] states a style of: those fields that are not
/// binary content (a file whatever the style), each by its shape, style
/// and explode, and the fields the body declares; and the names of those
/// fields. `null` where there are none.
(String, Set<String>)? _styledParts(
  DartType type,
  Map<String, FieldEncoding> encoding,
) {
  bool bytes(DartType t) => switch (_resolved(t)) {
    BytesType() => true,
    ListType(:final item) => _resolved(item) is BytesType,
    _ => false,
  };
  final objects = _objects(type) ?? const [];
  final (shapes, _) = _merged(
    objects,
    (_, t) => bytes(t) ? 'bytes' : _shape(t),
    '',
  );
  final styled = {
    for (final (key, shape) in shapes)
      if (encoding[key] case (final style, final explode, _)
          when shape != 'bytes' && shape.isNotEmpty)
        key:
            '${dartString(key)}: '
            '(${dartString(shape)}, ${dartString(style)}, $explode)',
  };
  if (styled.isEmpty) return null;
  final declared = {
    for (final (fields, _) in objects)
      for (final f in fields) dartString(f.json),
  };
  return (
    'const <String, (String, String, bool)>{${styled.values.join(', ')}}, '
        'const <String>{${declared.join(', ')}}',
    styled.keys.toSet(),
  );
}

/// An expression for the parameter [p] of a webhook or callback (one of
/// [params]) read from `request`, its query's pairs `query` and its
/// cookies' `cookies`.
String _readParam(Codec codec, ParamIR p, List<ParamIR> params) {
  final read = p.required
      ? 'igataRequiredRequestParameter'
      : 'igataRequestParameter';
  final type = p.required ? p.type : p.type.nonNull;
  final form = p.form;
  final (source, json) = switch (p.location) {
    ParamIn.header => (
      'request.headers[${dartString(p.json.toLowerCase())}]',
      form != null
          ? _formJson(
              type,
              _formObject(type, 'igataFormPairs(value)', form),
              form,
            )
          : _headerJson(
              type,
              'value',
              explode: p.explode,
              decode: p.percentEncoded,
            ),
    ),
    ParamIn.querystring when form != null => (
      'query.isEmpty ? null : ${_formObject(type, 'query', form)}',
      _formJson(type, 'value', form),
    ),
    // The query as it is sent.
    ParamIn.querystring => (
      "switch (request.url.query) { '' => null, final query => query }",
      'value',
    ),
    // A query or cookie parameter.
    _ => _readPair(p, type, params),
  };
  final decoded = json == 'value' && type == const PrimType(Prim.string)
      ? 'value'
      : codec.decode(type, json, r'\$');
  return '$read(request, ${dartString(p.location.name)}, '
      '${dartString(p.json)}, () => $source, (value) => $decoded)';
}

/// An expression for the value of [p], a query or cookie parameter of
/// [type] (one of [params]), from its pairs, and one for its JSON value
/// from that, `value`.
(String, String) _readPair(ParamIR p, DartType type, List<ParamIR> params) {
  final pairs = p.location == ParamIn.query
      ? 'query'
      : _rawCookie(p)
      ? 'rawCookies'
      : 'cookies';
  final name = dartString(p.json);
  if (p.form case final form?) {
    return (
      'igataFormValue($pairs, $name)',
      _formJson(type, _formObject(type, 'igataFormPairs(value)', form), form),
    );
  }
  final how = [
    if (p.style != 'form') ', style: ${dartString(p.style)}',
    if (!p.explode) ', explode: false',
  ].join();
  switch (_shape(type)) {
    case 'list':
      return (
        'igataFormList($pairs, $name$how)',
        _textJson(type, 'value', _Level.param),
      );
    case 'map':
      final deep = p.style == 'deepObject';
      // An exploded object reads every key no other parameter has.
      final except = p.explode && !deep
          ? ', except: const {${[for (final q in params)
              if (q.location == p.location) dartString(q.json)].join(', ')}}'
          : '';
      return (
        'igataFormMap($pairs, $name$how$except)',
        _textJson(type, 'value', deep ? _Level.deep : _Level.param),
      );
    default:
      return (
        'igataFormValue($pairs, $name)',
        _textJson(type, 'value', _Level.param),
      );
  }
}

/// [type] with its aliases resolved, and a class that holds a value as that
/// value's type, whose JSON it is.
DartType _resolved(DartType type) {
  var t = type;
  while (true) {
    switch (t) {
      case RefType(decl: AliasDecl(:final target)):
        t = target;
      case RefType(decl: HolderDecl(:final value)):
        t = value;
      default:
        return t;
    }
  }
}

/// How a parameter or form field of [type] is read: `list` (an array),
/// `map` (an object, [_objects]) or `value`.
String _shape(DartType type) => switch (_resolved(type)) {
  ListType() || RefType(decl: TupleDecl()) => 'list',
  _ when _objects(type) != null => 'map',
  _ => 'value',
};

/// The objects [type] is one of, each its fields and the type of its other
/// values (`null` where it does not say): a class's, a map's (no fields), or
/// a union's members' where each is one; `null` where it is not an object.
List<(List<Field>, DartType?)>? _objects(DartType type) {
  switch (_resolved(type)) {
    case RefType(decl: ClassDecl(:final fields, :final additional)):
      return [(fields, additional)];
    case MapType(:final value):
      return [(const <Field>[], value)];
    case RefType(decl: UnionDecl(:final variants)):
      final members = [for (final v in variants) _objects(v.type)];
      return members.contains(null) ? null : [for (final m in members) ...?m];
    default:
      return null;
  }
}

/// How an object of [objects] ([_objects]) is read: arms (key, expression)
/// for the keys they declare, and the expression for any other key. A key is
/// read as [read] reads the type the objects that declare it give it, and
/// any other key as it reads the type of their other values ([neutral] for
/// an object that does not say), where they read it alike; or else as
/// [neutral].
(List<(String, String)>, String) _merged(
  List<(List<Field>, DartType?)> objects,
  String Function(String? key, DartType type) read,
  String neutral,
) {
  final keys = <String, Set<String>>{};
  final others = <String>{};
  for (final (fields, additional) in objects) {
    for (final f in fields) {
      (keys[f.json] ??= {}).add(read(f.json, f.type));
    }
    others.add(additional == null ? neutral : read(null, additional));
  }
  String alike(Set<String> reads) => reads.length == 1 ? reads.single : neutral;
  return (
    [for (final MapEntry(:key, :value) in keys.entries) (key, alike(value))],
    alike(others),
  );
}

/// How the text of a parameter's or form field's value is read.
enum _Level {
  /// A parameter's or form field's: an array's items and an object's
  /// fields are [part]s.
  param,

  /// A part of one: an array or object is its JSON text.
  part,

  /// A `deepObject`'s: an object's fields are [deep], an array's items
  /// [part]s.
  deep,
}

/// An expression for the JSON value of [v], an expression for the text of
/// a parameter or form field (or a part of one) at [level], for [type] to
/// decode: a string is the text, a number or boolean the JSON value it
/// writes; an array is its items, an object (one of a union of objects too,
/// [_objects]) its fields, each read so ([_merged]); an array or object that
/// is a part of one is its JSON text. Any other union's value, an enum's of
/// values of several types and `Object?`'s are the text.
String _textJson(DartType type, String v, _Level level) {
  final t = _resolved(type);
  String scalar(String kind) => "igataTextScalar($v, '$kind')";
  if (_objects(t) case final objects?) {
    if (level == _Level.part) return scalar('json');
    final inner = level == _Level.deep ? _Level.deep : _Level.part;
    final (arms, otherwise) = _merged(
      objects,
      (_, type) => _textJson(type, 'x', inner),
      'x',
    );
    return _textMap(v, arms, otherwise);
  }
  switch (t) {
    case ListType() || RefType(decl: TupleDecl()) when level == _Level.part:
      return scalar('json');
    case PrimType(prim: Prim.string):
      return v;
    case PrimType(prim: Prim.boolean):
      return scalar('boolean');
    case PrimType():
      return scalar('number');
    case RefType(decl: EnumDecl(:final valueType)):
      return switch (valueType) {
        'int' || 'num' => scalar('number'),
        'bool' => scalar('boolean'),
        _ => v,
      };
    case ListType(:final item):
      return 'igataTextList($v, (i, p) => '
          '${_textJson(item, 'p', _Level.part)})';
    case RefType(decl: TupleDecl(:final items)):
      final arms = [
        for (final (i, item) in items.indexed)
          '$i => ${_textJson(item, 'p', _Level.part)}',
        '_ => p',
      ];
      return 'igataTextList($v, (i, p) => switch (i) { ${arms.join(', ')} })';
    default:
      return v;
  }
}

/// An expression for the fields of [v], each, `x` by its key `k`, read by
/// its arm of [arms] (key, expression), or else by [otherwise]: [v] itself
/// where each is read as it is.
String _textMap(String v, List<(String, String)> arms, String otherwise) {
  final kept = [
    for (final (key, e) in arms)
      if (e != otherwise) '${dartString(key)} => $e',
  ];
  if (kept.isEmpty && otherwise == 'x') return v;
  final read = kept.isEmpty
      ? otherwise
      : 'switch (k) { ${[...kept, '_ => $otherwise'].join(', ')} }';
  return 'igataTextMap($v, (k, x) => $read)';
}

/// An expression for the object a form's [pairs] (an expression) are, the
/// keys an object of [type] declares ([_objects]) read by their [encoding],
/// as the shape the objects that declare one give it ([_shape]); a key they
/// give shapes that differ is read as any other key is.
String _formObject(
  DartType type,
  String pairs,
  Map<String, FieldEncoding> encoding,
) {
  final (shapes, _) = _merged(
    _objects(type) ?? const [],
    (_, type) => _shape(type),
    '',
  );
  String property(String key, String shape, String style, bool explode) =>
      '${dartString(key)}: '
      '(${dartString(shape)}, ${dartString(style)}, $explode)';
  final properties = [
    for (final (key, shape) in shapes)
      if (shape.isNotEmpty)
        if (encoding[key] ?? ('form', true, false) case (
          final style,
          final explode,
          _,
        ))
          property(key, shape, style, explode),
  ];
  return 'igataFormObject($pairs, '
      'const <String, (String, String, bool)>{${properties.join(', ')}})';
}

/// An expression for the JSON value of [v], an expression for the object a
/// form is ([_formObject]), for [type] to decode: each field read as a
/// parameter is, by its [encoding] ([_merged]).
String _formJson(DartType type, String v, Map<String, FieldEncoding> encoding) {
  final (arms, otherwise) = _merged(
    _objects(type) ?? const [],
    (key, type) => _textJson(
      type,
      'x',
      encoding[key]?.$1 == 'deepObject' ? _Level.deep : _Level.param,
    ),
    'x',
  );
  return _textMap(v, arms, otherwise);
}

/// An expression for the JSON value of [parts], an expression for a
/// multipart body's parts by field name, for [type] to decode: each field
/// read by its property's type ([_partJson], [_merged]).
String _partsJson(DartType type, String parts) {
  final (arms, otherwise) = _merged(
    _objects(type) ?? const [],
    (_, type) => _partJson(type, 'x'),
    'igataPartValues(x)',
  );
  final cases = [
    for (final (key, e) in arms) '${dartString(key)} => $e',
    '_ => $otherwise',
  ];
  final read = arms.isEmpty ? otherwise : 'switch (k) { ${cases.join(', ')} }';
  return '{for (final MapEntry(key: k, value: x) in $parts.entries) k: $read}';
}

/// An expression for the JSON value of a multipart field of [type] from
/// [x], an expression for its parts: binary content is its part, an array
/// its parts' items (a tuple's each by its position), a union's or
/// `Object?`'s value its parts' ([_partItem]), and any other value its
/// first part's.
String _partJson(DartType type, String x) {
  switch (_resolved(type)) {
    case BytesType():
      return '$x.first';
    case ListType(:final item):
      return '[for (final p in $x) ${_partItem(item, 'p')}]';
    case RefType(decl: TupleDecl(:final items)):
      final arms = [
        for (final (i, item) in items.indexed) '$i => ${_partItem(item, 'p')}',
        '_ => igataPartValue(p)',
      ];
      return '[for (final (i, p) in $x.indexed) '
          'switch (i) { ${arms.join(', ')} }]';
    case AnyType() || RefType(decl: UnionDecl()):
      return 'igataPartValues($x)';
    case final t:
      return _partItem(t, '$x.first');
  }
}

/// An expression for the JSON value of a multipart part [p] (an expression)
/// for [type]: binary content is the part; a union's or `Object?`'s value
/// as `igataPartValue` reads it; any other value read from its text as a
/// part of a parameter is ([_textJson]).
String _partItem(DartType type, String p) => switch (_resolved(type)) {
  BytesType() => p,
  AnyType() || RefType(decl: UnionDecl()) => 'igataPartValue($p)',
  final t => _textJson(t, 'igataPartText($p)', _Level.part),
};

/// Writes `==` and `hashCode` of [className] by [fields] (name, and type,
/// none for an `int`).
void _equality(
  CodeWriter w,
  Codec codec,
  String className,
  List<(String, DartType?)> fields,
) {
  w
    ..line()
    ..line('@override');
  if (fields.isEmpty) {
    w
      ..line('bool operator ==(Object other) => other is $className;')
      ..line()
      ..line('@override')
      ..line('int get hashCode => ${dartString(className)}.hashCode;');
    return;
  }
  w.line('bool operator ==(Object other) =>');
  w.indent(() {
    w
      ..line('identical(this, other) ||')
      ..line('other is $className &&');
    for (var i = 0; i < fields.length; i++) {
      final (name, type) = fields[i];
      final mine = qualified(name, const {'other'});
      w.line(
        '    ${type == null ? '$mine == other.$name' : codec.equals(type, mine, 'other.$name')}'
        '${i == fields.length - 1 ? ';' : ' &&'}',
      );
    }
  });
  final hashes = [
    for (final (name, type) in fields)
      type == null ? name : codec.hash(type, name),
  ];
  w
    ..line()
    ..line('@override')
    ..line('int get hashCode => Object.hashAll([${hashes.join(', ')}]);');
}

/// Writes the variant of [hook]'s responses for [r]: its status, content
/// and headers, which `toRawResponse` writes.
void _hookResponse(CodeWriter w, Codec codec, HookIR hook, HookResponseIR r) {
  final v = r.variant;
  final fixed = _statusCode.hasMatch(r.status);
  final content = r.body;
  // Each field: its name, Dart type, whether it is required, and its
  // documentation.
  final fields = <(String, DartType, bool, Doc)>[
    if (content != null) ...[
      ('body', content.type, true, const Doc(description: 'The content.')),
      if (content.named)
        (
          'contentType',
          const PrimType(Prim.string, nullable: true),
          false,
          Doc(description: _contentTypeDoc(content)),
        ),
    ],
    for (final h in r.headers)
      (h.name, h.required ? h.type : h.type.asNullable, h.required, h.doc),
  ];
  w
    ..doc(r.doc, ['`${r.status}`'])
    ..block('final class $v extends ${hook.responseName} {', () {
      w.line('/// Creates the response.');
      final status = fixed ? '' : 'this.statusCode';
      if (fields.isEmpty) {
        w.line('const $v($status);');
      } else {
        w.block('const $v(${fixed ? '' : '$status, '}{', () {
          for (final (name, _, required, _) in fields) {
            w.line(required ? 'required this.$name,' : 'this.$name,');
          }
        }, '});');
      }
      w.line();
      if (fixed) {
        w
          ..line('@override')
          ..line('int get statusCode => ${int.parse(r.status)};');
      } else {
        w
          ..line(
            r.status == 'default'
                ? '/// The status code.'
                : '/// The status code, of `${r.status}`.',
          )
          ..line('@override')
          ..line('final int statusCode;');
      }
      for (final (i, (name, type, _, doc)) in fields.indexed) {
        w
          ..line()
          ..doc(doc, [
            if (i >= fields.length - r.headers.length)
              '`${r.headers[i - (fields.length - r.headers.length)].header}`',
          ])
          ..deprecated(doc)
          ..line('final ${codec.typeName(type)} $name;');
      }
      w.line();
      _toRawResponse(w, codec, r);
      _equality(w, codec, v, [
        ('statusCode', null),
        for (final (name, type, _, _) in fields) (name, type),
      ]);
      w
        ..line()
        ..line('@override')
        ..line("String toString() => '${dartStringBody(v)}(\$statusCode)';");
    });
}

/// Writes `toRawResponse` of the variant of [r]: its status, its headers in
/// the `simple` style, and its body as a request's is written.
void _toRawResponse(CodeWriter w, Codec codec, HookResponseIR r) {
  final content = r.body;
  // Whether the body may be sent as a stream (see `_toRawRequest`).
  final streams =
      content != null &&
      content.groups.any(
        (g) => switch (g.first.kind) {
          MediaKind.binary ||
          MediaKind.multipart ||
          MediaKind.jsonLines ||
          MediaKind.jsonSeq => true,
          _ => false,
        },
      );
  // What the block declares, which a header's name refers to instead of
  // the header.
  final locals = {
    'headers',
    if (content != null) 'body',
    if (streams) 'bodyStream',
    if (content != null && content.variants.isEmpty)
      ...switch (content.groups.single.first.kind) {
        MediaKind.form => const ['pairs'],
        MediaKind.multipart => const ['parts', 'content', 'type'],
        _ => const <String>[],
      },
  };
  w
    ..line('@override')
    ..block('RawResponse toRawResponse() {', () {
      if (_statusRange.hasMatch(r.status)) {
        w.line(
          'if (statusCode ~/ 100 != ${r.status[0]}) '
          "throw ArgumentError.value(statusCode, 'statusCode', "
          "'is not ${r.status.toUpperCase()}');",
        );
      }
      if (content == null && r.headers.isEmpty) {
        w.line('return RawResponse(statusCode: statusCode);');
        return;
      }
      w.line('final headers = <String, String>{};');
      for (final h in r.headers) {
        final value = qualified(h.name, locals);
        final header = 'headers[${dartString(h.header.toLowerCase())}]';
        if (h.media == null) {
          final how = [
            if (h.explode) ', explode: true',
            if (h.percentEncoded) ', encode: true',
          ].join();
          final type = h.required ? h.type : h.type.asNullable;
          w.line(
            'if (igataHeaderParameter(${codec.encode(type, value)}$how) '
            'case final value?) $header = value;',
          );
        } else {
          // Its text: JSON, or the string.
          final text = h.asJson
              ? 'igataJsonText(${codec.encode(h.type.nonNull, 'value')})'
              : 'value';
          w.line('if ($value case final value?) $header = $text;');
        }
      }
      if (content != null) {
        codec.usesBytes = true;
        w.line('Uint8List? body;');
        if (streams) w.line('Stream<List<int>>? bodyStream;');
        if (content.variants.isEmpty) {
          _encodeBody(
            w,
            codec,
            content,
            content.groups.single,
            'this.body',
            content.type,
          );
        } else {
          w.block('switch (this.body) {', () {
            for (var i = 0; i < content.variants.length; i++) {
              final group = content.groups[i];
              w.line('case ${content.variants[i]}(value: final value):');
              w.indent(
                () => _encodeBody(
                  w,
                  codec,
                  content,
                  group,
                  'value',
                  group.first.type,
                ),
              );
            }
          });
        }
      }
      w.block('return RawResponse(', () {
        w
          ..line('statusCode: statusCode,')
          ..line(
            'headers: {for (final MapEntry(:key, :value) in headers.entries) '
            'key: [value]},',
          );
        if (content != null) w.line('body: body,');
        if (streams) w.line('bodyStream: bodyStream,');
      }, ');');
    });
}
