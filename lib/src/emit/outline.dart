/// An outline of the generated API: its declarations without bodies, as a
/// `.d.ts` file is to TypeScript. The spec tests compare it with
/// expectations written by hand.
library;

import '../generate.dart';
import '../ir/nominal_ir.dart';
import '../ir/operations.dart';
import '../ir/semantics_ir.dart' show Doc;
import 'code_writer.dart';
import 'codec.dart';
import 'operation_emitter.dart';

/// The outline of [model]: its declarations in the order they are written,
/// then the operations and the servers, with the documentation comments
/// the code has.
///
/// ```text
/// /// A pet.
/// class Pet implements Animal {
///   required int id;
///   String? tag;              // optional: absent is null
///   Omittable<String?> nick;  // optional and nullable
///   required String nodeId; // 'node_id'
///   String get kind => 'pet'; // a value it always has
///   Map<String, String> additionalProperties;
///   absent 'secret';          // a key it never has
///   closed;                   // no key but its fields'
/// }
///
/// sealed class Animal { // oneOf, discriminator 'kind'
///   Pet = 'pet',              // a class of its own
///   AnimalString(String),     // a value wrapped
/// }
///
/// class Owner { // or null: the schema it names admits `null` too
///   required String name;
/// }
///
/// class Nested(List<Nested>); // a class that holds a value
///
/// class Pair(String item1, int item2); // a tuple's class
///
/// // GET /pets
/// query listPets: ListPets -> ListPetsResult {
///   int? limit; // query
///   200 ListPetsOk: List<Pet> (application/json) {
///     int? xRateLimit; // 'X-Rate-Limit': a header, read when called
///   }
///   2XX ListPets2XX: List<Pet> (application/json);
///   unexpected ListPetsUnexpected; // 204, 205: no content, which 2XX has
///   other ListPetsResultOther; // the variants but the 2xx ones
///   dataOrThrow: List<Pet>;
///   dataOrNull: List<Pet>?;  // none where dataOrThrow is void, Never or Null
/// }
///
/// // POST /notes
/// mutation postNote: PostNote -> PostNoteResult {
///   required Uri server;  // PostNoteServers: servers of its own
///   required String body; // text/plain, text/x-markdown
///   String? contentType;  // default: text/plain (defaults: one a variant)
///   201 PostNoteResult201;
///   unexpected PostNoteResultUnexpected;
///   other PostNoteResultOther;
///   dataOrThrow: void;
/// }
///
/// servers PostNoteServers {
///   server1({String region = 'us' /* 'us' | 'eu' */}) => 'https://{region}.example.com';
/// }
/// ```
String outline(ApiModel model) {
  final codec = Codec(inModels: true);
  final w = CodeWriter();
  var first = true;
  void gap() {
    if (!first) w.line();
    first = false;
  }

  for (final decl in model.decls) {
    gap();
    w
      ..doc(decl.doc)
      ..deprecated(decl.doc);
    // A typedef says `?` itself.
    final orNull = model.nullable.contains(decl);
    switch (decl) {
      case AliasDecl():
        w.line('typedef ${decl.name} = ${codec.typeName(decl.target)};');
      case HolderDecl():
        w.line(
          'class ${decl.name}(${codec.typeName(decl.value)});'
          '${orNull ? ' // or null' : ''}',
        );
      case TupleDecl(:final items):
        final fields = [
          for (var i = 0; i < items.length; i++)
            '${codec.typeName(items[i])} item${i + 1}',
        ];
        w.line(
          'class ${decl.name}(${fields.join(', ')})'
          '${_implements(decl.unions)};${orNull ? ' // or null' : ''}',
        );
      case EnumDecl():
        final implements = _implements(decl.unions);
        w.block(
          'enum ${decl.name}$implements {${orNull ? ' // or null' : ''}',
          () {
            for (final v in decl.values) {
              w.line('${v.name}(${dartValue(v.json)}),');
            }
          },
        );
      case UnionDecl():
        _union(w, codec, decl, orNull: orNull);
      case ClassDecl():
        _class(w, codec, decl, orNull: orNull);
    }
  }
  for (final op in model.operations) {
    gap();
    _operation(w, codec, op);
    if (op.servers.isNotEmpty) {
      gap();
      _servers(w, 'servers ${op.serversName} {', op.servers);
    }
    for (final hook in model.hooks) {
      if (hook.callback?.$2 != op) continue;
      gap();
      _hook(w, codec, hook);
    }
  }
  for (final hook in model.hooks) {
    if (hook.callback != null) continue;
    gap();
    _hook(w, codec, hook);
  }
  // The default server (`/`, without a description) is left out.
  final byDefault = switch (model.servers) {
    [ServerIR(url: '/', description: null)] => true,
    _ => false,
  };
  if (!byDefault) {
    gap();
    _servers(w, 'servers {', model.servers);
  }
  return '$w';
}

/// Writes the block [header] with a function for each of [servers].
void _servers(CodeWriter w, String header, List<ServerIR> servers) {
  w.block(header, () {
    for (final s in servers) {
      w.doc(Doc(description: s.description));
      final params = [
        for (final (raw, dart, d, values) in s.variables)
          [
            d == null
                ? 'required String $dart'
                : 'String $dart = ${dartString(d)}',
            if (raw != dart) ' /* ${dartString(raw)} */',
            if (values != null) ' /* ${values.map(dartString).join(' | ')} */',
          ].join(),
      ];
      w.line(
        '${s.name}(${params.isEmpty ? '' : '{${params.join(', ')}}'}) '
        '=> ${dartString(s.url)};',
      );
    }
  });
}

void _union(CodeWriter w, Codec codec, UnionDecl decl, {required bool orNull}) {
  final how = [
    decl.exactlyOne ? 'oneOf' : 'anyOf',
    if (decl.discriminator case final d?) 'discriminator ${dartString(d)}',
    if (orNull) 'or null',
  ].join(', ');
  w.block('sealed class ${decl.name}${_implements(decl.unions)} { // $how', () {
    for (final v in decl.variants) {
      final named = [
        ...v.discriminatorValues.map(dartString),
        if (v.discriminatorDefault) 'default',
      ];
      final values = named.isEmpty ? '' : ' = ${named.join(', ')}';
      w.line(
        v.direct
            ? '${v.name}$values,'
            : '${v.name}(${codec.typeName(v.type)})$values,',
      );
    }
  });
}

/// ` implements A, B` for the [unions] a declaration is a variant of.
String _implements(List<UnionDecl> unions) =>
    unions.isEmpty ? '' : ' implements ${unions.map((u) => u.name).join(', ')}';

void _class(CodeWriter w, Codec codec, ClassDecl decl, {required bool orNull}) {
  final implements = _implements(decl.unions);
  w.block('class ${decl.name}$implements {${orNull ? ' // or null' : ''}', () {
    for (final f in decl.fields) {
      w
        ..doc(f.doc)
        ..deprecated(f.doc);
      final key = f.json == f.name ? '' : ' // ${dartString(f.json)}';
      if (f.hasConstant) {
        w.line(
          '${codec.typeName(f.type)} get ${f.name} => '
          '${dartConst(f.constant)};$key',
        );
        continue;
      }
      final type = codec.typeName(f.type);
      w.line(switch (f.presence) {
        Presence.required ||
        Presence.requiredNullable => 'required $type ${f.name};$key',
        Presence.optional =>
          '${codec.typeName(f.type.asNullable)} ${f.name};$key',
        Presence.omittable =>
          'Omittable<${codec.typeName(f.type.asNullable)}> ${f.name};$key',
      });
    }
    if (decl.additional case final extra?) {
      w.line('Map<String, ${codec.typeName(extra)}> additionalProperties;');
    }
    for (final key in decl.shape.forbidden) {
      w.line('absent ${dartString(key)};');
    }
    final allowed = decl.shape.allowed;
    if (allowed != null) {
      final fields = {for (final f in decl.fields) f.json};
      w.line(
        allowed.length == fields.length && allowed.containsAll(fields)
            ? 'closed;'
            : 'closed to ${allowed.map(dartString).join(', ')};',
      );
    }
  });
}

void _operation(CodeWriter w, Codec codec, OperationIR op) {
  final kind = op.safe ? 'query' : 'mutation';
  w
    ..doc(op.doc)
    ..deprecated(op.doc)
    ..line('// ${op.method} ${op.path}');
  w.block('$kind ${op.member}: ${op.className} -> ${op.resultName} {', () {
    if (op.servers.isNotEmpty) {
      w.line('required Uri server; // ${op.serversName}');
    }
    for (final p in op.params) {
      _param(w, codec, p);
    }
    final body = op.body;
    if (body != null) {
      w
        ..doc(body.doc)
        ..line(
          '${body.required ? 'required ' : ''}'
          '${codec.typeName(body.type)} body; // ${_media(body.media)}',
        );
      if (body.named) _contentType(w, body);
    }
    for (final r in op.responses) {
      final data = r.dataType;
      final media = r.media.isEmpty ? '' : ' (${_media(r.media)})';
      final line =
          '${r.status} ${r.variant}'
          '${data == null ? '' : ': ${codec.typeName(data)}'}$media';
      w.doc(r.doc);
      if (r.headers.isEmpty) {
        w.line('$line;');
        continue;
      }
      w.block('$line {', () {
        for (final h in r.headers) {
          _header(w, codec, h);
        }
      });
    }
    if (op.unexpectedName.isNotEmpty) {
      final bodiless = op.unexpectedBodiless;
      w.line(
        'unexpected ${op.unexpectedName};'
        '${bodiless.isEmpty ? '' : ' // ${bodiless.join(', ')}'}',
      );
    }
    final (dataType, orNull, _) = dataOrThrowType(codec, op);
    w
      ..line('other ${op.otherName};')
      ..line('dataOrThrow: $dataType;');
    if (orNull != null) w.line('dataOrNull: $orNull;');
  });
}

/// A webhook or callback: its parameters and body, which the API sends, and
/// its responses, which the receiver does.
void _hook(CodeWriter w, Codec codec, HookIR hook) {
  final kind = hook.callback == null ? 'webhook' : 'callback';
  w
    ..doc(hook.doc)
    ..deprecated(hook.doc)
    ..line('// ${hook.method} ${hook.target}');
  w.block('$kind ${hook.member}: ${hook.className} -> ${hook.responseName} {', () {
    for (final p in hook.params) {
      _param(w, codec, p);
    }
    final body = hook.body;
    if (body != null) {
      w
        ..doc(body.doc)
        ..line(
          '${body.required ? 'required ' : ''}'
          '${codec.typeName(body.type)} body; // ${_media(body.media)}',
        );
    }
    for (final r in hook.responses) {
      final content = r.body;
      final line =
          '${r.status} ${r.variant}'
          '${content == null ? '' : ': ${codec.typeName(content.type)} (${_media(content.media)})'}';
      w.doc(r.doc);
      final named = content != null && content.named;
      if (r.headers.isEmpty && !named) {
        w.line('$line;');
        continue;
      }
      w.block('$line {', () {
        if (named) _contentType(w, content);
        for (final h in r.headers) {
          _header(w, codec, h);
        }
      });
    }
  });
}

/// The line of the parameter [p].
void _param(CodeWriter w, Codec codec, ParamIR p) {
  final type = codec.typeName(p.required ? p.type : p.type.asNullable);
  final how = [
    p.location.name,
    if (p.json != p.name) dartString(p.json),
    if (_styleSaid(p)) 'style ${p.style}',
    if (_explodeSaid(p)) p.explode ? 'explode' : 'no explode',
    if (p.allowReserved) 'allowReserved',
    if (p.form != null) 'form',
    for (final MapEntry(:key, value: (style, explode, allowReserved))
        in (p.form ?? const <String, FieldEncoding>{}).entries)
      [
        '${dartString(key)}: $style',
        if (explode) ' explode',
        if (allowReserved) ' allowReserved',
      ].join(),
  ].join(' ');
  w
    ..doc(p.doc)
    ..deprecated(p.doc)
    ..line('${p.required ? 'required ' : ''}$type ${p.name}; // $how');
}

/// The line of `contentType`, which [body] has: the media type each group
/// is sent as where the call names none.
void _contentType(CodeWriter w, BodyIR body) {
  final sent = [for (final g in body.groups) g.first.defaultType ?? 'none'];
  w.line(
    'String? contentType; // '
    '${sent.length == 1 ? 'default' : 'defaults'}: ${sent.join(', ')}',
  );
}

/// The line of the response header [h].
void _header(CodeWriter w, Codec codec, HeaderIR h) {
  final type = codec.typeName(h.required ? h.type : h.type.asNullable);
  final how = [
    if (h.header != h.name) dartString(h.header),
    if (h.explode) 'explode',
    ?h.media,
  ].join(' ');
  w
    ..doc(h.doc)
    ..deprecated(h.doc)
    ..line(
      '${h.required ? 'required ' : ''}$type ${h.name};'
      '${how.isEmpty ? '' : ' // $how'}',
    );
}

/// [media]'s media types, as written.
String _media(List<MediaIR> media) => media.map((m) => m.mediaType).join(', ');

/// Whether [p]'s style is not its location's default.
bool _styleSaid(ParamIR p) =>
    p.style !=
    switch (p.location) {
      ParamIn.query || ParamIn.cookie => 'form',
      ParamIn.path || ParamIn.header => 'simple',
      ParamIn.querystring => p.style,
    };

/// Whether [p]'s explode is not its style's default.
bool _explodeSaid(ParamIR p) =>
    p.location != ParamIn.querystring && p.explode != (p.style == 'form');
