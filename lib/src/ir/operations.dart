/// Operations: what each path's methods send and receive, as Dart types.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import '../options.dart';
import 'analyzer.dart';
import 'lowering.dart';
import 'lowering/type_relations.dart';
import 'name_allocator.dart';
import 'nominal_ir.dart';
import 'operations/encodings.dart';
import 'operations/fields.dart';
import 'operations/names.dart';
import 'operations/operation_ir.dart';
import 'operations/paths.dart';
import 'operations/responses.dart';
import 'operations/servers.dart';
import 'semantics_ir.dart';
import 'values.dart';

export 'operations/operation_ir.dart';

/// Names an operation's members take, which its parameters must not.
const _operationMembers = {
  'server', 'body', 'contentType', 'method', 'pathSegments', //
  'queryParametersAll', 'toRawRequest', 'decodeResponse',
  'readsStream', 'hashCode', 'runtimeType', 'toString', 'noSuchMethod', 'send',
};

/// A template expression in a path (`{id}`).
final _template = RegExp(r'\{([^}]*)\}');

/// [path] up to the first [mark] outside its `{…}`, and what follows that,
/// where it has one.
(String, String?) _cutAt(String mark, String path) {
  final marks = RegExp('${_template.pattern}|${RegExp.escape(mark)}');
  for (final match in marks.allMatches(path)) {
    if (match[0] == mark) {
      return (path.substring(0, match.start), path.substring(match.end));
    }
  }
  return (path, null);
}

/// A body: who sends it, and who reads it.
enum _Side(
  /// The view its schemas are read in.
  final View view,
) {
  /// An operation's request, which the client sends.
  request(View.write),

  /// An operation's response, which the client reads.
  response(View.read),
}

/// What a response's `content` is: its media types, the type of `data`
/// (`null` where there is none), and the variant each is read as, where
/// theirs differ.
typedef _ResponseContent = ({
  List<MediaIR> media,
  DartType? dataType,
  Map<MediaIR, VariantDecl> variants,
});

/// Reads the document's operations.
final class OperationReader(
  /// The analyzer.
  final Analyzer analyzer,

  /// The lowering.
  final Lowering lowering,

  /// Type names.
  final NameAllocator types,

  /// The options.
  final GenerateOptions options,
) {
  Document get _document => analyzer.document;

  Diagnostics get _diagnostics => _document.diagnostics;

  bool get _v32 => _document.version == OasVersion.v32;

  /// The schemas read that type nothing, each in the view of who has the
  /// value: those of what the operations take or give as text, bytes or a
  /// stream of untyped items.
  final List<(Node, View)> untyped = [];

  /// The operations of `paths`, in document order: their names claimed,
  /// their types not yet lowered.
  List<(OperationIR, Node, List<Node>)> collect() {
    final root = _document.root;
    final paths = root.member('paths');
    if (paths == null) return const [];
    final pathsMap = paths.map;
    if (pathsMap == null) {
      throw GenerateError(paths.at, 'paths must be an object');
    }
    final found = <(String, String, Node, List<Node>)>[];
    for (final path in pathsMap.keys) {
      if (path.startsWith('x-')) continue;
      final layers = pathItem(_document, paths.child(path));
      for (final (method, op) in operationsOf(layers, v32: _v32)) {
        _ids.check(op, described(paths.child(path), method));
        found.add((path, method, op, layers));
      }
    }
    final names = operationNames(
      _diagnostics,
      [
        for (final (path, method, _, _) in found)
          (method, path, described(paths.child(path), method).at),
      ],
      [
        for (final (path, method, op, _) in found)
          operationBase(op, method, path),
      ],
    );
    final out = <(OperationIR, Node, List<Node>)>[];
    for (var i = 0; i < found.length; i++) {
      final (path, method, op, layers) = found[i];
      final pascal = pascalCase(names[i]);
      final m = op.map!;
      final summary = m['summary'];
      final description = m['description'];
      final fixed = isFixed(method);
      final className = types.allocate('${pascal}Operation');
      final resultName = types.allocate('${pascal}Result');
      final ir = OperationIR(
        method: displayMethod(method),
        path: path,
        at: op.at,
        member: names[i],
        className: className,
        resultName: resultName,
        safe: fixed && safeMethods.contains(method.toUpperCase()),
        doc: Doc(
          title: summary is String ? summary : null,
          description: description is String ? description : null,
          deprecated: m['deprecated'] == true,
        ),
        serversName: serversOf(op, layers) == null
            ? ''
            : types.allocate('${pascal}Servers'),
      );
      out.add((ir, op, layers));
    }
    return out;
  }

  /// The `operationId`s met so far.
  final OperationIds _ids = OperationIds();

  /// The result variants' names, claimed after every operation's own.
  void claimResultNames(List<(OperationIR, Node, List<Node>)> ops) {
    for (final (ir, op, _) in ops) {
      _statuses[ir] = [];
      final responses = op.member('responses');
      final m = responses?.map;
      if (m != null) {
        for (final status in m.keys) {
          if (status.startsWith('x-')) continue;
          final word = status == 'default' ? 'Default' : status.toUpperCase();
          _statuses[ir]!.add((status, types.allocate('${ir.resultName}$word')));
        }
        // A response to HEAD has no content whatever its status.
        if (ir.method != 'HEAD') {
          for (final code in bodiless) {
            if (m.containsKey(code)) continue;
            final taker = [
              for (final s in m.keys)
                if (s.toUpperCase() == '${code[0]}XX') s,
              if (m.containsKey('default')) 'default',
            ].firstOrNull;
            if (taker != null &&
                hasContent(_document, responses!.child(taker))) {
              ir.unexpectedBodiless.add(int.parse(code));
            }
          }
        }
      }
      ir.otherName = types.allocate('${ir.resultName}Other');
      if (!_statuses[ir]!.any((s) => s.$1 == 'default') ||
          ir.unexpectedBodiless.isNotEmpty) {
        ir.unexpectedName = types.allocate('${ir.resultName}Unexpected');
      }
      ir.futureName = types.allocate('${ir.resultName}Future');
    }
  }

  final Map<OperationIR, List<(String, String)>> _statuses = {};

  /// Lowers [ir]'s parameters, body and responses, and reads its servers.
  void read(OperationIR ir, Node op, List<Node> layers) {
    _params(ir, op, layers);
    _body(ir, op);
    _responses(ir, op);
    if (serversOf(op, layers) case final servers?) {
      ir.servers.addAll(serverList(servers));
    }
  }

  void _params(OperationIR ir, Node op, List<Node> layers) {
    final byName = <String, ParamIR>{};
    ir.params.addAll(
      _readParams(
        op,
        layers,
        NameAllocator(_operationMembers),
        View.write,
        pascalCase(ir.member),
        path: byName,
      ),
    );
    // The path's parts. Appended to the server's URL, as OpenAPI says, the
    // path's `?` starts the query, and its `#` the fragment, which HTTP does
    // not send; but not those of a parameter's name.
    final (sent, _) = _cutAt('#', ir.path);
    final (path, query) = _cutAt('?', sent);
    if (query != null) {
      for (final pair in query.split('&')) {
        final parts = pair.split('=');
        ir.pathQuery.add((parts.first, parts.skip(1).join('=')));
      }
    }
    var at = 0;
    for (final match in _template.allMatches(path)) {
      if (match.start > at) {
        ir.pathParts.add(PathPart(path.substring(at, match.start)));
      }
      final name = match[1]!;
      final param = byName[name];
      if (param == null) {
        throw GenerateError(
          ir.at,
          'the path has {$name}, which no path parameter declares; OpenAPI '
          'requires one for each',
        );
      }
      ir.pathParts.add(PathPart('', param: param));
      at = match.end;
    }
    if (at < path.length) ir.pathParts.add(PathPart(path.substring(at)));
  }

  /// The parameters of the operation [op] and its Path Item [layers] in
  /// [view], required ones first, each group in document order, named past
  /// [members], their inline types after [hint]; path parameters go into
  /// [path] by name too.
  List<ParamIR> _readParams(
    Node op,
    List<Node> layers,
    NameAllocator members,
    View view,
    String hint, {
    required Map<String, ParamIR> path,
  }) {
    final params = <(Node, Node)>[]; // (as written, resolved)
    void collect(Node owner) {
      final list = owner.member('parameters');
      if (list == null) return;
      final items = list.list;
      if (items == null) {
        throw GenerateError(list.at, 'parameters must be an array');
      }
      for (var i = 0; i < items.length; i++) {
        final written = list.child('$i');
        final p = deref(_document, written, 'a parameter');
        final m = p.map!;
        final name = m['name'];
        final location = m['in'];
        if (name is! String || location is! String) {
          throw GenerateError(p.at, 'a parameter must have name and in');
        }
        bool same((Node, Node) other) {
          final o = other.$2.map!;
          if (o['in'] != location) return false;
          if (location == 'querystring') return true;
          final otherName = o['name'] as String;
          return location == 'header'
              ? otherName.toLowerCase() == name.toLowerCase()
              : otherName == name;
        }

        params.removeWhere(same);
        params.add((written, p));
      }
    }

    for (final layer in layers.reversed) {
      collect(layer);
    }
    collect(op);
    final ordered = <ParamIR>[];
    for (final (written, p) in params) {
      final m = p.map!;
      final name = m['name'] as String;
      final location = switch (m['in']) {
        'path' => ParamIn.path,
        'query' => ParamIn.query,
        'querystring' when _v32 => ParamIn.querystring,
        'header' => ParamIn.header,
        'cookie' => ParamIn.cookie,
        _ => null,
      };
      if (location == null) continue;
      if (location == ParamIn.header &&
          const {
            'accept',
            'content-type',
            'authorization',
          }.contains(name.toLowerCase())) {
        continue;
      }
      final required = location == ParamIn.path || boolean(p, 'required');
      var (type, form) = _paramType(p, view, '$hint${pascalCase(name)}');
      if (!required) type = type.asNullable;
      final style =
          field<String>(p, 'style', 'a string') ??
          switch (location) {
            ParamIn.query || ParamIn.cookie || ParamIn.querystring => 'form',
            ParamIn.path || ParamIn.header => 'simple',
          };
      final explode =
          field<bool>(p, 'explode', 'a boolean') ??
          (style == 'form' || style == 'cookie');
      final description =
          refDescription(_document, written) ?? m['description'];
      // Its schema's default and constraints are noted too.
      final schema = p.member('schema');
      final noted = schema == null ? Doc.none : analyzer.analyze(schema).noted;
      final param = ParamIR(
        json: name,
        name: memberName(name, members),
        location: location,
        type: type,
        required: required,
        style: style,
        explode: explode,
        // 3.0 and 3.1 apply it to a query; 3.2 where the style
        // percent-encodes, which a header and the cookie style do not.
        allowReserved:
            boolean(p, 'allowReserved') &&
            switch (location) {
              ParamIn.query => true,
              ParamIn.path => _v32,
              ParamIn.cookie => _v32 && style == 'form',
              ParamIn.header || ParamIn.querystring => false,
            },
        percentEncoded:
            location == ParamIn.header && !_v32 && p.member('schema') != null,
        doc: Doc(
          description: description is String ? description : null,
          deprecated: m['deprecated'] == true,
          hasDefault: noted.hasDefault,
          defaultValue: noted.defaultValue,
          constraints: noted.constraints,
        ),
        form: form,
      );
      ordered.add(param);
      if (location == ParamIn.path) path[name] = param;
    }
    return [
      ...ordered.where((p) => p.required),
      ...ordered.where((p) => !p.required),
    ];
  }

  /// A parameter's type in [view]: its schema, or its `content`'s (form,
  /// with its encoding) or text.
  (DartType, Map<String, FieldEncoding>?) _paramType(
    Node p,
    View view,
    String hint,
  ) {
    final (schema, content) = schemaOrContent(_document, p, 'a parameter');
    if (schema != null) {
      return (lowering.lower(analyzer.analyze(schema), view, hint), null);
    }
    final (mediaType, media) = content!;
    final s = media.member('schema');
    // Read where it is not the type too, so that its errors and the keywords
    // it ignores are reported.
    final read = s == null ? null : analyzer.analyze(s);
    if (mediaKind(mediaType) == MediaKind.form && read != null) {
      return (lowering.lower(read, view, hint), stylesOf(media));
    }
    // The call passes the serialized text.
    if (s != null) untyped.add((s, view));
    return (const PrimType(Prim.string), null);
  }

  void _body(OperationIR ir, Node op) {
    final raw = op.member('requestBody');
    if (raw == null) return;
    final body = deref(_document, raw, 'a request body');
    if (getOrHead(ir.method)) {
      if (body.map!['required'] == true) {
        _diagnostics.warn(
          raw.at,
          'a required request body on GET or HEAD is left out: a browser '
          'cannot send one',
        );
      }
      return;
    }
    final content = bodyContent(body);
    final description =
        refDescription(_document, raw) ?? body.map!['description'];
    ir.body = _sentBody(
      content,
      _Side.request,
      required: boolean(body, 'required'),
      doc: Doc(description: description is String ? description : null),
      hint: '${pascalCase(ir.member)}Request',
      union: '${pascalCase(ir.member)}Body',
      at: body.at,
      members: NameAllocator({
        ..._operationMembers,
        for (final p in ir.params) p.name,
      }),
    );
  }

  /// The Dart name of [h], a part's header, after its part: its property,
  /// `part<position>`, or `items`.
  static String _partHeaderName(PartHeaderIR h, NameAllocator names) =>
      memberName(
        '${h.property ?? (h.position != null ? 'part${h.position}' : 'items')}'
        ' ${h.header.header}',
        names,
      );

  /// The body [content] is, as [side] sends it, or `null` where it has no
  /// media type: media types of one kind and type, encoded alike, are one
  /// body, or one variant of the sealed class [union] (at [at]); its own
  /// declarations are named after [hint].
  BodyIR? _sentBody(
    Node content,
    _Side side, {
    required bool required,
    required Doc doc,
    required String hint,
    required String union,
    required String at,
    required NameAllocator members,
  }) {
    final media = _content(content, side, hint);
    // No representation: no body can be passed.
    if (media.isEmpty) return null;
    // A typedef is the type it names.
    final byKind = <(MediaKind, DartType, String), List<MediaIR>>{};
    for (final m in media) {
      (byKind[(m.kind, spelledOut(m.type), m.encodingKey)] ??= []).add(m);
    }
    final groups = byKind.values.toList();
    // The headers of the parts each body is sent with are the call's, but
    // a stream's, which are each item's.
    for (final group in groups) {
      if (group.first.type is StreamType) continue;
      for (final h in group.first.partHeaders) {
        h
          ..name = _partHeaderName(h, members)
          ..required = h.header.required && required && groups.length == 1;
      }
    }
    if (groups.length == 1) {
      return BodyIR(
        required: required,
        media: media,
        groups: groups,
        type: required ? media.first.type : media.first.type.asNullable,
        doc: doc,
      );
    }
    final decl = _mediaUnion(union, doc, at, content, groups);
    final type = RefType(decl);
    return BodyIR(
      required: required,
      media: media,
      groups: groups,
      type: required ? type : type.asNullable,
      doc: doc,
      variants: decl.variants,
    );
  }

  /// Declares the sealed class [name] (at [at]) of a variant for each of
  /// [groups], the media types of [content] that are one, named after its
  /// kind.
  UnionDecl _mediaUnion(
    String name,
    Doc doc,
    String at,
    Node content,
    List<List<MediaIR>> groups,
  ) {
    final decl = UnionDecl(
      lowering.ask(TypeName.of(name)),
      doc,
      at,
      exactlyOne: true,
    );
    lowering.decls.add(decl);
    final used = NameAllocator();
    for (final group in groups) {
      final m = group.first;
      final word = switch (m.kind) {
        MediaKind.json => 'Json',
        MediaKind.jsonLines => 'JsonLines',
        MediaKind.jsonSeq => 'JsonSeq',
        MediaKind.form => 'Form',
        MediaKind.multipart => 'Multipart',
        MediaKind.binary => 'Bytes',
        MediaKind.text => 'Text',
        MediaKind.events => 'Events',
      };
      decl.variants.add(
        VariantDecl(
          wrapper: lowering.ask(decl.inside(used.allocate(word))),
          type: m.type,
          shape: DecodeShape.any,
          at: content.child(m.mediaType).at,
        ),
      );
    }
    return decl;
  }

  /// What the `content` of each response is, by its key: that of a response
  /// several operations refer to is read once, and its types are declared
  /// once, named after the first of them.
  final Map<String, _ResponseContent> _received = {};

  /// Reads the [content] of a response, documented by [doc], of the
  /// operation whose name in Pascal case is [name], for the status [word].
  _ResponseContent _receivedContent(
    Node content, {
    required Doc doc,
    required String name,
    required String word,
  }) {
    final media = _content(content, _Side.response, '${name}Response$word');
    if (media.isEmpty) {
      return (media: media, dataType: null, variants: const {});
    }
    // A typedef is the type it names.
    final byKind = <(MediaKind, DartType), List<MediaIR>>{};
    for (final m in media) {
      (byKind[(m.kind, spelledOut(m.type))] ??= []).add(m);
    }
    if ({for (final (_, type) in byKind.keys) type}.length == 1) {
      return (media: media, dataType: media.first.type, variants: const {});
    }
    final groups = byKind.values.toList();
    final decl = _mediaUnion(
      '${name}Data$word',
      doc,
      content.at,
      content,
      groups,
    );
    return (
      media: media,
      dataType: RefType(decl),
      variants: {
        for (final (i, group) in groups.indexed)
          for (final m in group) m: decl.variants[i],
      },
    );
  }

  /// The media types of a `content`, each with its type, as [side] sends or
  /// reads it.
  List<MediaIR> _content(Node content, _Side side, String hint) {
    final view = side.view;
    final c = content.map;
    if (c == null) throw GenerateError(content.at, 'content must be an object');
    final out = <MediaIR>[];
    for (final mediaType in c.keys) {
      checkMediaType(content, mediaType);
      final media = _v32
          ? deref(_document, content.child(mediaType), 'a media type')
          : content.child(mediaType);
      if (media.map == null) {
        throw GenerateError(media.at, 'a media type must be an object');
      }
      var kind = mediaKind(mediaType);
      // Read where they are not the type too, so that their errors and the
      // keywords they ignore are reported.
      final schema = media.member('schema');
      final read = schema == null ? null : analyzer.analyze(schema);
      final itemSchema = _v32 ? media.member('itemSchema') : null;
      final item = itemSchema == null ? null : analyzer.analyze(itemSchema);
      // A wildcard's body of binary content is sent and read as it is.
      if (kind == MediaKind.json &&
          read != null &&
          essence(mediaType).contains('*') &&
          lowering.isBinary(read)) {
        kind = MediaKind.binary;
      }
      if (schema != null &&
          switch (kind) {
            MediaKind.jsonLines ||
            MediaKind.jsonSeq ||
            MediaKind.events => item == null,
            MediaKind.text || MediaKind.binary => true,
            MediaKind.json || MediaKind.form || MediaKind.multipart => false,
          }) {
        untyped.add((schema, view));
      }
      DartType type;
      var encoding = const <String, FieldEncoding>{};
      var partTypes = const <String, String>{};
      List<String?>? prefixTypes;
      String? itemType;
      var prefixNames = const <String?>[];
      String? itemName;
      switch (kind) {
        case MediaKind.json:
          type = read == null
              ? const AnyType()
              : lowering.lower(read, view, hint);
        // A stream of items, which `itemSchema` types; `schema` describes
        // the content whole.
        case MediaKind.jsonLines:
        case MediaKind.jsonSeq:
          type = StreamType(
            item == null
                ? const AnyType()
                : lowering.lower(item, view, '${hint}Item'),
          );
        case MediaKind.events:
          type = StreamType(
            item == null ? null : lowering.lower(item, view, '${hint}Item'),
          );
        case MediaKind.text:
          type = const PrimType(Prim.string);
        // What is read is bytes; what is sent, content.
        case MediaKind.binary:
          type = BytesType(received: view == View.read);
        // A form or multipart body is its schema. A response's is read in
        // the style its encoding states: 3.0 and 3.1 apply Encoding Objects
        // to requests only.
        case MediaKind.form:
        case MediaKind.multipart:
          if (kind == MediaKind.multipart && item != null) {
            // In 3.2 a multipart body with an itemSchema is a stream of its
            // parts, each an item, of the media type its prefixEncoding or
            // itemEncoding names; a multipart/form-data request's named as
            // an array's are.
            type = StreamType(lowering.lowerPart(item, view, '${hint}Item'));
            (prefixTypes, itemType) = positionalTypes(media);
            if (side == _Side.request &&
                essence(mediaType) == 'multipart/form-data') {
              (prefixNames, itemName) = _positionalNames(media, type);
            }
          } else if (read == null) {
            type = const MapType(AnyType());
          } else if (kind == MediaKind.multipart && _v32 && _isArray(read)) {
            // In 3.2 a multipart body that is an array is its parts by
            // position, each of the media type its prefixEncoding or
            // itemEncoding names. A multipart/form-data request's are named
            // by the Content-Disposition header those Encoding Objects
            // state, as OpenAPI says they must be; a response's are read by
            // position, and need no names.
            type = lowering.lowerMultipartArray(read, view, hint);
            (prefixTypes, itemType) = positionalTypes(media);
            if (side == _Side.request &&
                essence(mediaType) == 'multipart/form-data') {
              (prefixNames, itemName) = _positionalNames(media, type);
            }
          } else if (kind == MediaKind.multipart && side == _Side.response) {
            // A response's parts are read by their own headers, but a
            // multipart/form-data field's in a style (3.2).
            type = lowering.lowerMultipart(read, view, hint);
            if (_v32) {
              positionalTypes(media);
              if (essence(mediaType) == 'multipart/form-data') {
                encoding = stylesOf(media);
              }
            }
          } else if (kind == MediaKind.form && side == _Side.response) {
            type = lowering.lower(read, view, hint);
            if (_v32) encoding = stylesOf(media);
          } else if (kind == MediaKind.multipart) {
            if (_v32) positionalTypes(media);
            type = lowering.lowerMultipart(read, view, hint);
            // In 3.1 and 3.2 a multipart/form-data field whose encoding
            // states style, explode or allowReserved is serialized in its
            // style, its contentType ignored.
            if (_document.version.isJsonSchema &&
                essence(mediaType) == 'multipart/form-data') {
              encoding = stylesOf(media);
            }
            partTypes = {
              for (final MapEntry(:key, :value) in partTypesOf(media).entries)
                if (!encoding.containsKey(key)) key: value,
            };
          } else {
            type = lowering.lower(read, view, hint);
            encoding = stylesOf(media);
          }
      }
      var partHeaders = const <PartHeaderIR>[];
      if (kind == MediaKind.multipart) {
        partHeaders = _partHeaders(
          media,
          mediaType,
          side,
          type,
          hint: hint,
          stream: type is StreamType,
          positional: prefixTypes != null,
        );
        // A stream's item is a record of its value and its headers.
        if (type case StreamType(:final item) when partHeaders.isNotEmpty) {
          final names = NameAllocator(const {'value'});
          for (final h in partHeaders) {
            h.name = memberName(h.header.header, names);
          }
          type = StreamType(
            item,
            headers: [
              for (final h in partHeaders)
                (
                  h.name,
                  h.header.required ? h.header.type : h.header.type.asNullable,
                ),
            ],
          );
        }
      }
      out.add(
        MediaIR(
          mediaType,
          kind,
          type,
          encoding: encoding,
          partTypes: partTypes,
          prefixTypes: prefixTypes,
          itemType: itemType,
          prefixNames: prefixNames,
          itemName: itemName,
          partHeaders: partHeaders,
        ),
      );
    }
    return out;
  }

  /// The names of the parts of [media], a 3.2 `multipart/form-data` body
  /// that is an array of [type]: those its `prefixEncoding` names by
  /// position, and its `itemEncoding` past them. Every part the type admits
  /// must have one.
  (List<String?>, String?) _positionalNames(Node media, DartType type) {
    final prefix = media.member('prefixEncoding')?.list?.length ?? 0;
    final names = [
      for (var i = 0; i < prefix; i++)
        _partName(media.child('prefixEncoding').child('$i')),
    ];
    final item = media.member('itemEncoding');
    final itemName = item == null ? null : _partName(item);
    // A tuple has its items; another array any number.
    final count = switch (type.throughAliases) {
      RefType(decl: TupleDecl(:final items)) => items.length,
      _ => null,
    };
    for (var i = 0; count == null ? i <= names.length : i < count; i++) {
      if ((i < names.length ? names[i] : itemName) == null) {
        throw GenerateError(
          media.at,
          'its part $i has no name: a multipart/form-data body that is an '
          'array names its parts in the Content-Disposition headers of its '
          'prefixEncoding and itemEncoding',
        );
      }
    }
    return (names, itemName);
  }

  /// The name the Encoding Object [encoding] gives its part: its
  /// `Content-Disposition` header's (by any case), whose schema must admit
  /// one value, `form-data` with a `name`; `null` where it states none.
  String? _partName(Node encoding) {
    final headers = encoding.member('headers');
    final m = headers?.map;
    if (m == null) return null;
    final key = m.keys
        .where((k) => k.toLowerCase() == 'content-disposition')
        .firstOrNull;
    if (key == null) return null;
    final header = deref(_document, headers!.child(key), 'a header');
    final (schema, content) = schemaOrContent(_document, header, 'a header');
    final s = schema ?? content!.$2.member('schema');
    final at = (s ?? header).at;
    final literals = s == null ? null : analyzer.analyze(s).literals;
    if (literals case [final String value]) {
      return formDataName(value) ??
          (throw GenerateError(
            at,
            "a multipart/form-data part's Content-Disposition must be "
            'form-data with a name',
          ));
    }
    throw GenerateError(
      at,
      "a part's Content-Disposition must be one string (const) for its name "
      'to be known',
    );
  }

  /// Whether [info] is an array (and maybe `null`), through its `$ref`.
  bool _isArray(Info info) {
    final target = info.alias == null ? info : analyzer.analyze(info.alias!);
    return target.array != null &&
        target.effectiveKinds & ~Kind.nul == Kind.array;
  }

  void _responses(OperationIR ir, Node op) {
    final rs = responsesOf(_document, op);
    if (rs == null) return;
    final names = _statuses[ir] ?? const [];
    // HTTP sends a response to HEAD, and a 204, 205 or 304, without content:
    // what the document gives them is not read.
    final head = ir.method == 'HEAD';
    for (final (status, variant) in names) {
      final r = deref(_document, rs.child(status), 'a response');
      final content = head || bodiless.contains(status)
          ? null
          : r.member('content');
      final word = status == 'default' ? 'Default' : status.toUpperCase();
      final description =
          refDescription(_document, rs.child(status)) ?? r.map!['description'];
      final doc = Doc(description: description is String ? description : null);
      final received = content == null
          ? null
          : _received[content.key] ??= _receivedContent(
              content,
              doc: doc,
              name: pascalCase(ir.member),
              word: word,
            );
      final media = received?.media ?? const <MediaIR>[];
      final names = NameAllocator(_variantMembers);
      final headers = _headers(
        r,
        '${pascalCase(ir.member)}Response$word',
        view: View.read,
        names: names,
      );
      // The headers of its parts are getters too, but a stream's, which are
      // each item's.
      for (final m in media) {
        if (m.type is StreamType) continue;
        for (final h in m.partHeaders) {
          h.name = _partHeaderName(h, names);
        }
      }
      ir.responses.add(
        ResponseIR(
          status: status,
          variant: variant,
          media: media,
          dataType: received?.dataType,
          variants: received?.variants ?? const {},
          doc: doc,
          headers: headers,
        ),
      );
    }
  }

  /// Names a response header's getter must not take: its variant's
  /// members.
  static const _variantMembers = {
    'status',
    'response',
    'data',
    'dataOrThrow',
    'dataOrNull',
    'when',
    'maybeWhen', //
  };

  /// The headers of the response [r] (but `Content-Type`, which OpenAPI
  /// ignores) in [view], named by [names], their inline types named after
  /// [hint].
  List<HeaderIR> _headers(
    Node r,
    String hint, {
    required View view,
    required NameAllocator names,
  }) {
    final headers = r.member('headers');
    if (headers == null) return const [];
    final m = headers.map;
    if (m == null) throw GenerateError(headers.at, 'headers must be an object');
    return [
      for (final header in m.keys)
        if (header.toLowerCase() != 'content-type')
          _header(
            headers,
            header,
            hint,
            view,
            (raw) => memberName(raw, names),
          ).$1,
    ];
  }

  /// The header [header] of [headers], a `headers` map, in [view], named by
  /// [name], its inline types named after [hint]; and where its Header
  /// Object is. One of `content` that is [sent] is the text the call
  /// serializes, as a parameter's is.
  (HeaderIR, String) _header(
    Node headers,
    String header,
    String hint,
    View view,
    String Function(String raw) name, {
    bool sent = false,
  }) {
    final written = headers.child(header);
    final h = deref(_document, written, 'a header');
    final (schema, content) = schemaOrContent(_document, h, 'a header');
    final typeHint = '$hint${pascalCase(header)}';
    final DartType type;
    String? media;
    var asJson = false;
    if (content == null) {
      type = lowering.lower(analyzer.analyze(schema!), view, typeHint);
    } else {
      final (mediaType, mediaNode) = content;
      media = mediaType;
      final s = mediaNode.member('schema');
      // Read where it is not the type too, so that its errors and the
      // keywords it ignores are reported.
      final read = s == null ? null : analyzer.analyze(s);
      asJson = !sent && mediaKind(mediaType) == MediaKind.json;
      if (!asJson && s != null) untyped.add((s, view));
      type = !asJson
          ? const PrimType(Prim.string)
          : read == null
          ? const AnyType()
          : lowering.lower(read, view, typeHint);
    }
    final hm = h.map!;
    final description = refDescription(_document, written) ?? hm['description'];
    // Its schema's default and constraints are noted too.
    final noted = schema == null ? Doc.none : analyzer.analyze(schema).noted;
    return (
      HeaderIR(
        header: header,
        name: name(header),
        type: type,
        required: boolean(h, 'required'),
        explode: boolean(h, 'explode'),
        asJson: asJson,
        percentEncoded: content == null && !_v32,
        media: media,
        doc: Doc(
          description: description is String ? description : null,
          deprecated: hm['deprecated'] == true,
          hasDefault: noted.hasDefault,
          defaultValue: noted.defaultValue,
          constraints: noted.constraints,
        ),
      ),
      h.at,
    );
  }

  /// The headers the Encoding Objects of [media], a multipart body of
  /// [mediaType] of [type] that [side] sends or reads, state for its parts
  /// (none in a response before 3.2, which applies Encoding Objects to
  /// requests only): those of `encoding` by property, else those of
  /// `prefixEncoding` by position and `itemEncoding`'s; but `Content-Type`,
  /// which OpenAPI ignores, and a `multipart/form-data` part's
  /// `Content-Disposition`, which names it. Their inline types are named
  /// after [hint]. A stream's ([stream]) are each item's: those of every
  /// Encoding Object as one, by name.
  List<PartHeaderIR> _partHeaders(
    Node media,
    String mediaType,
    _Side side,
    DartType type, {
    required String hint,
    required bool stream,
    required bool positional,
  }) {
    if (side == _Side.response && !_v32) return const [];
    final formData = essence(mediaType) == 'multipart/form-data';
    final view = side.view;
    List<(HeaderIR, String)> of(Node encoding, String hint) {
      final headers = encoding.member('headers');
      final m = headers?.map;
      if (m == null) return const [];
      return [
        for (final header in m.keys)
          if (header.toLowerCase() != 'content-type' &&
              !(formData && header.toLowerCase() == 'content-disposition'))
            _header(
              headers!,
              header,
              hint,
              view,
              (_) => '',
              sent: side == _Side.request,
            ),
      ];
    }

    final out = <PartHeaderIR>[];
    for (final MapEntry(key: property, value: encoding)
        in (stream ? const <String, Node>{} : encodingsOf(media)).entries) {
      for (final (h, at) in of(encoding, '$hint${pascalCase(property)}')) {
        out.add(
          PartHeaderIR(
            h,
            at,
            property: property,
            each: _listField(type, property),
          ),
        );
      }
    }
    if (!positional) return out;
    final prefix = media.member('prefixEncoding');
    final count = prefix?.list?.length ?? 0;
    final item = media.member('itemEncoding');
    final positions = [
      for (var i = 0; i < count; i++) of(prefix!.child('$i'), '${hint}Part$i'),
    ];
    final items = item == null ? null : of(item, '${hint}Items');
    if (!stream) {
      for (final (i, headers) in positions.indexed) {
        for (final (h, at) in headers) {
          out.add(PartHeaderIR(h, at, position: i));
        }
      }
      for (final (h, at) in items ?? const <(HeaderIR, String)>[]) {
        out.add(PartHeaderIR(h, at, each: true));
      }
      return out;
    }
    // Each item's: a header is required where every part must have it.
    final byName = <String, List<(HeaderIR, String)>>{};
    for (final (h, at) in [...positions.expand((p) => p), ...?items]) {
      (byName[h.header.toLowerCase()] ??= []).add((h, at));
    }
    final governing = [...positions, ?items];
    for (final same in byName.values) {
      final (h, at) = same.first;
      for (final (other, otherAt) in same.skip(1)) {
        if (other.type != h.type ||
            other.explode != h.explode ||
            other.asJson != h.asJson ||
            other.percentEncoded != h.percentEncoded ||
            other.media != h.media) {
          throw GenerateError(
            otherAt,
            'the header ${other.header} of the parts of a stream must be '
            'read alike in each Encoding Object that states it',
          );
        }
      }
      final required =
          items != null &&
          governing.every(
            (headers) => headers.any(
              (e) =>
                  e.$1.header.toLowerCase() == h.header.toLowerCase() &&
                  e.$1.required,
            ),
          );
      out.add(
        PartHeaderIR(
          HeaderIR(
            header: h.header,
            name: '',
            type: h.type,
            required: required,
            explode: h.explode,
            asJson: h.asJson,
            percentEncoded: h.percentEncoded,
            media: h.media,
            doc: h.doc,
          ),
          at,
        ),
      );
    }
    return out;
  }

  /// Whether the property [property] of [type], a multipart body, is a
  /// list, whose items are its parts.
  static bool _listField(DartType type, String property) =>
      switch (type.throughAliases) {
        RefType(decl: ClassDecl(:final fields)) => fields.any(
          (f) => f.json == property && f.type.throughAliases is ListType,
        ),
        _ => false,
      };

  /// The document's `servers`: without them, or with none, one whose URL is
  /// `/`, as OpenAPI says.
  List<ServerIR> servers() => documentServers(_document);
}
