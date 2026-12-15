/// An outline of the generated API: its declarations without bodies, as a
/// `.d.ts` file is to TypeScript. The spec tests compare it with
/// expectations written by hand.
library;

import 'package:igata/src/emit/code_writer.dart';
import 'package:igata/src/emit/codec.dart';
import 'package:igata/src/emit/operations/results.dart';
import 'package:igata/src/generate.dart';
import 'package:igata/src/ir/nominal_ir.dart';
import 'package:igata/src/ir/operations/operation_ir.dart';
import 'package:igata/src/ir/semantics_ir.dart' show Doc;

/// The outline of [model]: its declarations in the order they are written,
/// then the operations and the servers, with the documentation comments
/// the code has.
///
/// ```text
/// /// A pet.
/// class Pet implements Animal {
///   required int id;
///   String? tag;              // optional: absent is null
///   IgataOmittable<String?> nick; // optional and nullable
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
///   future ListPetsResultFuture; // the extension on the result's Future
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
///   future PostNoteResultFuture;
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
          'IgataOmittable<${codec.typeName(f.type.asNullable)}> ${f.name};$key',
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
      for (final p in body.partHeaders) {
        _partHeader(w, codec, p, p.fieldType, required: p.required);
      }
    }
    for (final r in op.responses) {
      final data = r.dataType;
      final media = r.media.isEmpty ? '' : ' (${_media(r.media)})';
      final line =
          '${r.status} ${r.variant}'
          '${data == null ? '' : ': ${codec.typeName(data)}'}$media';
      w.doc(r.doc);
      final parts = [
        for (final m in r.media)
          if (m.type is! StreamType) ...m.partHeaders,
      ];
      if (r.headers.isEmpty && parts.isEmpty) {
        w.line('$line;');
        continue;
      }
      w.block('$line {', () {
        for (final h in r.headers) {
          _header(w, codec, h);
        }
        for (final p in parts) {
          _partHeader(w, codec, p, p.getterType, required: false);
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
      ..line('future ${op.futureName};')
      ..line('dataOrThrow: $dataType;');
    if (orNull != null) w.line('dataOrNull: $orNull;');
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

/// The line of [p], a header of parts: the operation's field, or the
/// result's getter, of [type]; what it is of (a property, a position or
/// the items past them), `each` where it has a value for each part, and
/// `required` where each part must have it.
void _partHeader(
  CodeWriter w,
  Codec codec,
  PartHeaderIR p,
  DartType type, {
  required bool required,
}) {
  final h = p.header;
  final of = switch ((p.property, p.position)) {
    (final property?, _) => dartString(property),
    (_, final position?) => '[$position]',
    _ => 'items',
  };
  final how = [
    dartString(h.header),
    'of $of',
    if (p.each) 'each',
    if (h.required) 'required',
    if (h.explode) 'explode',
    ?h.media,
  ].join(' ');
  w
    ..doc(h.doc)
    ..deprecated(h.doc)
    ..line(
      '${required ? 'required ' : ''}${codec.typeName(type)} ${p.name}; // $how',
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
