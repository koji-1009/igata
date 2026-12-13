/// Operations: what each path's methods send and receive, as Dart types.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import '../options.dart';
import 'analyzer.dart';
import 'lowering.dart';
import 'name_allocator.dart';
import 'nominal_ir.dart';
import 'operations/encodings.dart';
import 'operations/fields.dart';
import 'operations/operation_ir.dart';
import 'operations/paths.dart';
import 'operations/servers.dart';
import 'semantics_ir.dart';
import 'values.dart';

export 'operations/operation_ir.dart';
export 'operations/servers.dart' show serverVariable;

/// Names the extension's methods must not take: the client's members, which
/// would hide them.
const _extensionMembers = {
  'send', 'baseUrl', 'withFetch', 'withHeaders', 'withContext', 'withSend', //
  'hashCode', 'runtimeType', 'toString', 'noSuchMethod',
};

/// Names an operation's members take, which its parameters must not.
const _operationMembers = {
  'server', 'body', 'contentType', 'method', 'pathSegments', //
  'queryParametersAll', 'toRawRequest', 'decodeResponse',
  'readsStream', 'hashCode', 'runtimeType', 'toString', 'noSuchMethod', 'send',
};

/// A template expression in a path (`{id}`).
final _template = RegExp(r'\{([^}]*)\}');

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
        _checkId(op, described(paths.child(path), method));
        found.add((path, method, op, layers));
      }
    }
    final bases = <String>[];
    for (final (path, method, op, _) in found) {
      final base = camelCase(_raw(op, methodPath(method, path)));
      bases.add(
        reservedWords.contains(base) || _extensionMembers.contains(base)
            ? '$base\$'
            : base,
      );
    }
    final names = _names([
      for (final (path, method, _, _) in found)
        (method, path, paths.child(path).child(method).at),
    ], bases);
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
        // A fixed field's method is its name in capitals; another is as
        // written, methods being case-sensitive.
        method: fixed ? method.toUpperCase() : method,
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

  /// Where each `operationId` describes an operation, which OpenAPI requires
  /// to be unique.
  final Map<String, Node> _ids = {};

  /// Notes the `operationId` of [op], the operation described at [described]
  /// (a path's method); one another operation has is an error, also where it
  /// is the same Operation Object, reached through a Path Item two paths
  /// share, which describes an operation under each.
  void _checkId(Node op, Node described) {
    final id = op.map!['operationId'];
    if (id != null && id is! String) {
      throw GenerateError(
        op.child('operationId').at,
        'operationId must be a string',
      );
    }
    if (id is String) {
      final known = _ids[id];
      if (known != null && known.key != described.key) {
        throw GenerateError(
          described.at,
          'operationId ${_quote(id)} is also ${known.at}\'s; OpenAPI '
          'requires it to be unique',
        );
      }
      _ids[id] = described;
    }
  }

  /// What the operation [op] is named after: its `operationId`, or else
  /// [otherwise].
  String _raw(Node op, String otherwise) {
    final id = op.map!['operationId'];
    return id is String && words(id).isNotEmpty ? id : otherwise;
  }

  /// The names of the operations [found] (method; path; where to warn),
  /// which would be [bases]: a name several would take (as `/user-groups`
  /// and `/user_groups` do) is the first's by method, then by path, as
  /// written, and the others are numbered in that order, past every name
  /// taken, with a warning.
  List<String> _names(
    List<(String, String, String)> found,
    List<String> bases,
  ) {
    final byBase = <String, List<int>>{};
    for (var i = 0; i < bases.length; i++) {
      (byBase[bases[i]] ??= []).add(i);
    }
    for (final group in byBase.values) {
      group.sort((a, b) {
        final (methodA, whereA, _) = found[a];
        final (methodB, whereB, _) = found[b];
        final byMethod = methodA.compareTo(methodB);
        return byMethod != 0 ? byMethod : whereA.compareTo(whereB);
      });
    }
    final members = NameAllocator(byBase.keys);
    final names = List.of(bases);
    for (final MapEntry(key: base, value: group) in byBase.entries) {
      final (firstMethod, firstWhere, _) = found[group.first];
      for (final i in group.skip(1)) {
        final name = names[i] = members.allocate(base);
        _diagnostics.warn(
          found[i].$3,
          'named $name, as ${displayMethod(firstMethod)} $firstWhere is named '
          '$base',
        );
      }
    }
    return names;
  }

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
          for (final code in _bodiless) {
            if (m.containsKey(code)) continue;
            final taker = [
              for (final s in m.keys)
                if (s.toUpperCase() == '${code[0]}XX') s,
              if (m.containsKey('default')) 'default',
            ].firstOrNull;
            if (taker != null && _hasContent(responses!.child(taker))) {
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
    }
  }

  /// The codes HTTP sends without content (RFC 9110).
  static const _bodiless = ['204', '205', '304'];

  /// Whether the response [node] has content: a media type.
  bool _hasContent(Node node) {
    final content = deref(_document, node, 'a response').member('content');
    if (content == null) return false;
    final m = content.map;
    if (m == null) throw GenerateError(content.at, 'content must be an object');
    return m.isNotEmpty;
  }

  final Map<OperationIR, List<(String, String)>> _statuses = {};

  static String _quote(String s) => '"${s.replaceAll('"', r'\"')}"';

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
    // path's `?` starts the query.
    final question = ir.path.indexOf('?');
    final path = question < 0 ? ir.path : ir.path.substring(0, question);
    if (question >= 0) {
      for (final pair in ir.path.substring(question + 1).split('&')) {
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
      return (lowering.lower(read, view, hint), encodingOf(media));
    }
    // The call passes the serialized text.
    return (const PrimType(Prim.string), null);
  }

  void _body(OperationIR ir, Node op) {
    final raw = op.member('requestBody');
    if (raw == null) return;
    final body = deref(_document, raw, 'a request body');
    if (_getOrHead(ir.method)) {
      if (body.map!['required'] == true) {
        _diagnostics.warn(
          raw.at,
          'a required request body on GET or HEAD is left out: a browser '
          'cannot send one',
        );
      }
      return;
    }
    final content = _bodyContent(body);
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
    );
  }

  /// Whether [method] is GET or HEAD, on which a browser cannot send a
  /// request body and OpenAPI 3.0 has consumers ignore one. A body on the
  /// other methods is kept, DELETE's in 3.0 too, although 3.0 has consumers
  /// ignore it where HTTP/1.1 leaves its meaning open: clients send it, and
  /// APIs require it (GitHub's, in its 3.0 description as in its 3.1 one).
  static bool _getOrHead(String method) => method == 'GET' || method == 'HEAD';

  /// The `content` of the Request Body Object [body], which it must have.
  Node _bodyContent(Node body) {
    final content = body.member('content');
    if (content == null) {
      throw GenerateError(body.at, 'a request body must have content');
    }
    return content;
  }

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
  }) {
    final media = _content(content, side, hint);
    // No representation: no body can be passed.
    if (media.isEmpty) return null;
    final byKind = <(MediaKind, DartType, String), List<MediaIR>>{};
    for (final m in media) {
      (byKind[(m.kind, m.type, m.encodingKey)] ??= []).add(m);
    }
    final groups = byKind.values.toList();
    if (groups.length == 1) {
      return BodyIR(
        required: required,
        media: media,
        groups: groups,
        type: required ? media.first.type : media.first.type.asNullable,
        doc: doc,
      );
    }
    final decl = UnionDecl(types.allocate(union), doc, at, exactlyOne: true);
    lowering.decls.add(decl);
    final variantNames = <String>[];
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
        // What is sent of events is text.
        MediaKind.text || MediaKind.events => 'Text',
      };
      final name = types.allocate('${decl.name}${used.allocate(word)}');
      variantNames.add(name);
      decl.variants.add(
        VariantDecl(
          name: name,
          type: m.type,
          shape: DecodeShape.any,
          at: content.child(m.mediaType).at,
        ),
      );
    }
    final type = RefType(decl);
    return BodyIR(
      required: required,
      media: media,
      groups: groups,
      type: required ? type : type.asNullable,
      doc: doc,
      variants: variantNames,
    );
  }

  /// The one type of [media], the media types of [content], or `Object?`
  /// where theirs differ, which is noted: the type of [what].
  DartType _oneType(List<MediaIR> media, Node content, String what) {
    final first = media.first.type;
    if (media.every((x) => x.type == first)) return first;
    _diagnostics.info(
      content.at,
      'its media types are of different types, so $what is Object?',
    );
    return const AnyType();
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
      // Servers send events to clients: elsewhere they are text.
      if (side != _Side.response && kind == MediaKind.events) {
        kind = MediaKind.text;
      }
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
      final DartType type;
      var encoding = const <String, FieldEncoding>{};
      var partTypes = const <String, String>{};
      List<String?>? prefixTypes;
      String? itemType;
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
        // A form or multipart body is its schema, but an operation's
        // response, which is text.
        case MediaKind.form:
        case MediaKind.multipart:
          if (side == _Side.response) {
            type = const PrimType(Prim.string);
          } else if (read == null) {
            type = const MapType(AnyType());
          } else if (kind == MediaKind.multipart && _v32 && _isArray(read)) {
            // In 3.2 a multipart body that is an array is its parts by
            // position, each of the media type its prefixEncoding or
            // itemEncoding names.
            if (essence(mediaType) == 'multipart/form-data') {
              throw GenerateError(
                media.at,
                'a multipart/form-data body that is an array names its parts '
                'by their Encoding Objects\' headers, which igata does not '
                'read',
              );
            }
            type = lowering.lowerMultipartArray(read, view, hint);
            (prefixTypes, itemType) = positionalTypes(media);
          } else if (kind == MediaKind.multipart) {
            if (_v32) positionalTypes(media);
            type = lowering.lowerMultipart(read, view, hint);
            // In 3.1 and 3.2 a multipart/form-data field whose encoding
            // states style, explode or allowReserved is serialized in its
            // style, its contentType ignored.
            if (_document.version.isJsonSchema &&
                essence(mediaType) == 'multipart/form-data') {
              encoding = encodingOf(media, styledOnly: true);
            }
            partTypes = {
              for (final MapEntry(:key, :value) in partTypesOf(media).entries)
                if (!encoding.containsKey(key)) key: value,
            };
          } else {
            type = lowering.lower(read, view, hint);
            encoding = encodingOf(media);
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
        ),
      );
    }
    return out;
  }

  /// Whether [info] is an array (and maybe `null`), through its `$ref`.
  bool _isArray(Info info) {
    final target = info.alias == null ? info : analyzer.analyze(info.alias!);
    return target.array != null &&
        target.effectiveKinds & ~Kind.nul == Kind.array;
  }

  /// The `responses` of [op], or `null` where it has none (which 3.0
  /// requires).
  Node? _responsesOf(Node op) {
    final rs = op.member('responses');
    if (rs == null) {
      if (!_document.version.isJsonSchema) {
        _diagnostics.warn(
          op.at,
          'OpenAPI 3.0 requires responses; none is typed',
        );
      }
      return null;
    }
    final m = rs.map;
    if (m == null) throw GenerateError(rs.at, 'responses must be an object');
    if (m.keys.every((k) => k.startsWith('x-'))) {
      _diagnostics.warn(
        rs.at,
        'OpenAPI requires at least one response code in responses; none is '
        'typed',
      );
    }
    return rs;
  }

  void _responses(OperationIR ir, Node op) {
    final rs = _responsesOf(op);
    if (rs == null) return;
    final names = _statuses[ir] ?? const [];
    // HTTP sends a response to HEAD, and a 204, 205 or 304, without content:
    // what the document gives them is not read.
    final head = ir.method == 'HEAD';
    for (final (status, variant) in names) {
      final r = deref(_document, rs.child(status), 'a response');
      final content = head || _bodiless.contains(status)
          ? null
          : r.member('content');
      final word = status == 'default' ? 'Default' : status.toUpperCase();
      final media = content == null
          ? const <MediaIR>[]
          : _content(
              content,
              _Side.response,
              '${pascalCase(ir.member)}Response$word',
            );
      final description =
          refDescription(_document, rs.child(status)) ?? r.map!['description'];
      ir.responses.add(
        ResponseIR(
          status: status,
          variant: variant,
          media: media,
          dataType: media.isEmpty ? null : _oneType(media, content!, 'data'),
          doc: Doc(description: description is String ? description : null),
          headers: _headers(
            r,
            '${pascalCase(ir.member)}Response$word',
            view: View.read,
            reserved: _variantMembers,
          ),
        ),
      );
    }
  }

  /// Names a response header's getter must not take: its variant's
  /// members.
  static const _variantMembers = {
    'status', 'response', 'data', 'dataOrThrow', 'dataOrNull', //
  };

  /// The headers of the response [r] (but `Content-Type`, which OpenAPI
  /// ignores) in [view], named past [reserved], their inline types named
  /// after [hint].
  List<HeaderIR> _headers(
    Node r,
    String hint, {
    required View view,
    required Set<String> reserved,
  }) {
    final headers = r.member('headers');
    if (headers == null) return const [];
    final m = headers.map;
    if (m == null) throw GenerateError(headers.at, 'headers must be an object');
    final names = NameAllocator(reserved);
    final out = <HeaderIR>[];
    for (final header in m.keys) {
      if (header.toLowerCase() == 'content-type') continue;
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
        asJson = mediaKind(mediaType) == MediaKind.json;
        type = !asJson
            ? const PrimType(Prim.string)
            : read == null
            ? const AnyType()
            : lowering.lower(read, view, typeHint);
      }
      final hm = h.map!;
      final description =
          refDescription(_document, written) ?? hm['description'];
      // Its schema's default and constraints are noted too.
      final noted = schema == null ? Doc.none : analyzer.analyze(schema).noted;
      out.add(
        HeaderIR(
          header: header,
          name: memberName(header, names),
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
      );
    }
    return out;
  }

  /// The document's `servers`: without them, or with none, one whose URL is
  /// `/`, as OpenAPI says.
  List<ServerIR> servers() => documentServers(_document);
}
