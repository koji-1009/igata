/// Operations: what each path's methods send and receive, as Dart types.
library;

import 'dart:convert';

import '../diagnostics.dart';
import '../loader/document.dart';
import '../options.dart';
import 'analyzer.dart';
import 'lowering.dart';
import 'name_allocator.dart';
import 'nominal_ir.dart';
import 'semantics_ir.dart';
import 'values.dart';

/// Where a parameter is.
enum ParamIn {
  /// In the path.
  path,

  /// In the query.
  query,

  /// The whole query string (3.2).
  querystring,

  /// A header.
  header,

  /// A cookie.
  cookie,
}

/// A parameter of an operation.
final class ParamIR({
  /// Its name in the request.
  required final String json,

  /// Its Dart name.
  required final String name,

  /// Where it is.
  required final ParamIn location,

  /// Its type (nullable when it is optional).
  required final DartType type,

  /// Whether the call must pass it.
  required final bool required,

  /// Its serialization style.
  required final String style,

  /// Whether arrays and objects explode.
  required final bool explode,

  /// Whether reserved characters are sent as they are: in a query, and in
  /// 3.2 in a path and a form-style cookie.
  required final bool allowReserved,

  /// Its documentation.
  required final Doc doc,

  /// Whether its text is percent-encoded: a header of OpenAPI 3.0 or 3.1
  /// defined by `schema`, whose `simple` style is RFC 6570's (3.2 sends
  /// headers as they are).
  final bool percentEncoded = false,

  /// Where its `content` is `application/x-www-form-urlencoded`: the
  /// encoding of its properties that `encoding` names. The call passes the
  /// object, which is sent as that form: the query string itself (in
  /// `querystring`), or the value of the parameter.
  final Map<String, FieldEncoding>? form,
});

/// How a form's property is sent: its style, whether its arrays and objects
/// explode, and whether reserved characters are sent as they are.
typedef FieldEncoding = (String style, bool explode, bool allowReserved);

/// A part of a path: text, or a parameter.
final class const PathPart(
  /// The text, when it is text.
  final String text, {

  /// The parameter, when it is one.
  final ParamIR? param,
});

/// One media type of a body.
final class MediaIR(
  /// The media type as documented.
  final String mediaType,

  /// How it is read and written.
  final MediaKind kind,

  /// The Dart type of its content.
  final DartType type, {

  /// For a form: the encoding of each property its `encoding` names.
  final Map<String, FieldEncoding> encoding = const {},

  /// For a multipart body: the media type of each property's parts, where
  /// its encoding names one.
  final Map<String, String> partTypes = const {},

  /// For a multipart body that is an array (3.2), whose items are its parts
  /// by position: the media type of each part its `prefixEncoding` names,
  /// by position (`null` where it names none). `null` for any other body.
  final List<String?>? prefixTypes,

  /// For such a body: the media type its `itemEncoding` names for the parts
  /// past [prefixTypes].
  final String? itemType,
}) {
  /// [encoding], [partTypes], [prefixTypes] and [itemType] as one value:
  /// media types of one kind and type that are encoded alike are one body.
  String get encodingKey => jsonEncode([
    for (final key in {...encoding.keys, ...partTypes.keys}.toList()..sort())
      [key, '${encoding[key]}', '${partTypes[key]}'],
    if (prefixTypes != null) [prefixTypes, itemType],
  ]);

  /// Whether it is a range (`*/*`, `image/*`).
  bool get isRange => essence(mediaType).contains('*');

  /// The content type to send where the call names none: the media type,
  /// or for a range the one it stands for (`application/json` for JSON
  /// under `*/*` or `application/*`, `application/octet-stream` for bytes
  /// there, `text/plain` for `text/*`, `multipart/form-data` for
  /// `multipart/*`); `null` for another range (`image/*`).
  String? get defaultType {
    if (!isRange) return mediaType;
    return switch ((essence(mediaType), kind)) {
      ('*/*' || 'application/*', MediaKind.json) => 'application/json',
      ('*/*' || 'application/*', MediaKind.binary) =>
        'application/octet-stream',
      ('text/*', _) => 'text/plain',
      ('multipart/*', _) => 'multipart/form-data',
      _ => null,
    };
  }
}

/// A request body.
final class BodyIR({
  /// Whether the call must pass it.
  required final bool required,

  /// Its media types, in document order.
  required final List<MediaIR> media,

  /// Its media types by the body, or the variant, each is sent as: those
  /// of one kind and Dart type together, in document order.
  required final List<List<MediaIR>> groups,

  /// The type of the operation's `body`.
  required final DartType type,

  /// Its documentation.
  required final Doc doc,

  /// When there are several [groups]: the sealed class's variant for each,
  /// by name.
  final List<String> variants = const [],
}) {
  /// Whether the call names the media type to send (`contentType`): the
  /// body, or a variant of it, can be sent as more than one.
  bool get named => groups.any((g) => g.length > 1 || g.first.isRange);
}

/// A header of a documented response.
final class HeaderIR({
  /// Its name, as the document writes it.
  required final String header,

  /// Its getter's name.
  required final String name,

  /// The type of its value.
  required final DartType type,

  /// Whether the response must have it.
  required final bool required,

  /// Whether an object's text is `key=value` parts.
  required final bool explode,

  /// Whether its text is JSON: a JSON media type's content.
  required final bool asJson,

  /// Its documentation.
  required final Doc doc,

  /// Whether its text is percent-encoded: one of OpenAPI 3.0 or 3.1 defined
  /// by `schema`, whose `simple` style is RFC 6570's.
  final bool percentEncoded = false,

  /// The media type of its `content`, where it is defined by one.
  final String? media,
});

/// A documented response.
final class ResponseIR({
  /// `200`, `2XX` or `default`.
  required final String status,

  /// The result variant's class name.
  required final String variant,

  /// Its media types.
  required final List<MediaIR> media,

  /// The type of `data`, or `null` when it has no content.
  required final DartType? dataType,

  /// Its description.
  required final Doc doc,

  /// Its headers, in document order, but `Content-Type`.
  final List<HeaderIR> headers = const [],
}) {
  /// Whether it is a documented success (a 2xx code or `2XX`).
  bool get isSuccess => status.startsWith('2');
}

/// An operation.
final class OperationIR({
  /// The method, as sent (`GET`, `COPY`).
  required final String method,

  /// The path template.
  required final String path,

  /// Where it is.
  required final String at,

  /// The name of its method in the extension.
  required final String member,

  /// Its class.
  required final String className,

  /// Its result's sealed class.
  required final String resultName,

  /// Whether the method is safe (a `QueryOperation`).
  required final bool safe,

  /// Its documentation.
  required final Doc doc,

  /// The class of its [servers]' functions; empty where it has none.
  final String serversName = '',
}) {
  /// The sealed class of every variant but the documented 2xx ones: those
  /// `dataOrThrow` throws for.
  String otherName = '';

  /// The variant for undocumented statuses (without `default`), and for
  /// [unexpectedBodiless]; empty where there is none.
  String unexpectedName = '';

  /// The codes HTTP sends without content (204, 205, 304) that the document
  /// does not list, which a range or `default` with content would take.
  final List<int> unexpectedBodiless = [];

  /// The servers that serve it in place of the document's: its own, or
  /// else its path item's.
  final List<ServerIR> servers = [];

  /// The path's parts, before any `?`.
  final List<PathPart> pathParts = [];

  /// The query its path has after `?`, pair by pair as written (encoded).
  final List<(String, String)> pathQuery = [];

  /// Its parameters, in the order the constructor takes them.
  final List<ParamIR> params = [];

  /// Its request body.
  BodyIR? body;

  /// Its responses, in document order.
  final List<ResponseIR> responses = [];

  /// Whether a `default` response is documented.
  bool get hasDefault => responses.any((r) => r.status == 'default');
}

/// A webhook or a callback: an operation the API sends, which a receiver
/// reads and answers.
///
/// A webhook has no [callback].
final class HookIR({
  /// The method, as the API sends it (`POST`, `PURGE`).
  required final String method,

  /// The webhook's name, or the callback's expression.
  required final String target,

  /// Where it is.
  required final String at,

  /// Its name, which its classes are named after.
  required final String member,

  /// The class of its request.
  required final String className,

  /// The sealed class of its responses.
  required final String responseName,

  /// Its documentation.
  required final Doc doc,

  /// A callback's: the callback's name and the operation it is of.
  final (String, OperationIR)? callback,
}) {
  /// Its parameters, in the order the constructor takes them.
  final List<ParamIR> params = [];

  /// Its request body.
  ReceivedBodyIR? body;

  /// Its responses, in document order.
  final List<HookResponseIR> responses = [];
}

/// The request body of a webhook or callback, as its receiver reads it.
final class ReceivedBodyIR({
  /// Whether the request must have it.
  required final bool required,

  /// Its media types, in document order.
  required final List<MediaIR> media,

  /// The type it is read as: its media types', or `Object?` where they
  /// differ.
  required final DartType type,

  /// Its documentation.
  required final Doc doc,
});

/// A documented response of a webhook or callback, which its receiver
/// sends.
final class HookResponseIR({
  /// `200`, `2XX` or `default`.
  required final String status,

  /// The variant's class name.
  required final String variant,

  /// Its description.
  required final Doc doc,

  /// Its content, as a request body is sent; `null` where it has none.
  final BodyIR? body,

  /// Its headers, in document order, but `Content-Type`.
  final List<HeaderIR> headers = const [],
});

/// A server of the document.
final class ServerIR(
  /// Its member name.
  final String name,

  /// Its URL template.
  final String url,

  /// Its description.
  final String? description,

  /// Its variables: name, Dart name, default (`null` for a name in the URL
  /// that `variables` does not have), allowed values.
  final List<(String, String, String?, List<String>?)> variables,
);

const _methods = [
  'get',
  'put',
  'post',
  'delete',
  'options',
  'head',
  'patch',
  'trace',
];

const _safe = {'GET', 'HEAD', 'OPTIONS', 'TRACE', 'QUERY'};

/// Names the extension's methods must not take: the client's members, which
/// would hide them.
const _extensionMembers = {
  'send', 'baseUrl', 'withBaseUrl', 'withOrigin', 'withFetch', //
  'withHeaders', 'withContext', 'withSend', 'hashCode', 'runtimeType',
  'toString', 'noSuchMethod',
};

/// Names an operation's members take, which its parameters must not.
const _operationMembers = {
  'server', 'body', 'contentType', 'method', 'pathSegments', //
  'queryParametersAll', 'canonicalKey', 'toRawRequest', 'decodeResponse',
  'readsStream', 'hashCode', 'runtimeType', 'toString', 'noSuchMethod', 'send',
};

/// A template expression in a path (`{id}`), and a segment that is one.
final _template = RegExp(r'\{([^}]*)\}');
final _segmentTemplate = RegExp(r'^\{([^}]*)\}$');

/// A variable in a server's URL (`{region}`).
final serverVariable = RegExp(r'\{([^{}]*)\}');

/// A body: who sends it, and who reads it.
enum _Side(
  /// The view its schemas are read in.
  final View view,
) {
  /// An operation's request, which the client sends.
  request(View.write),

  /// An operation's response, which the client reads.
  response(View.read),

  /// A webhook's or callback's request, which the receiver reads.
  hookRequest(View.read),

  /// A webhook's or callback's response, which the receiver sends.
  hookResponse(View.write),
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
      final layers = _pathItem(paths.child(path));
      for (final (method, op) in _operationsOf(layers)) {
        _checkId(op, _described(paths.child(path), method));
        found.add((path, method, op, layers));
      }
    }
    final bases = <String>[];
    for (final (path, method, op, _) in found) {
      final base = camelCase(_raw(op, _methodPath(method, path)));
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
      final fixed = _methods.contains(method) || method == 'query';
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
        safe: fixed && _safe.contains(method.toUpperCase()),
        doc: Doc(
          title: summary is String ? summary : null,
          description: description is String ? description : null,
          deprecated: m['deprecated'] == true,
        ),
        serversName: _serversOf(op, layers) == null
            ? ''
            : types.allocate('${pascal}Servers'),
      );
      out.add((ir, op, layers));
    }
    return out;
  }

  /// Where each `operationId` describes an operation, which OpenAPI requires
  /// to be unique among those of paths, webhooks and callbacks.
  final Map<String, Node> _ids = {};

  /// Notes the `operationId` of [op], the operation described at [described]
  /// (a path's, webhook's or callback's method); one another operation has
  /// is an error, also where it is the same Operation Object, reached through
  /// a Path Item or Callback Object two of them share, which describes an
  /// operation under each.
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

  /// What the operation [op] is named after: its `operationId`, or else (or
  /// with `--naming method-path`) [otherwise].
  String _raw(Node op, String otherwise) {
    final id = op.map!['operationId'];
    return options.naming == Naming.operationId &&
            id is String &&
            words(id).isNotEmpty
        ? id
        : otherwise;
  }

  /// The names of the operations [found] (method; path, webhook's name or
  /// callback's expression; where to warn), which would be [bases]: a name
  /// several would take (as `/user-groups` and `/user_groups` do) is the
  /// first's by method, then by path, name or expression, as written, and
  /// the others are numbered in that order, past every name taken, with a
  /// warning.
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
          'named $name, as ${_display(firstMethod)} $firstWhere is named '
          '$base',
        );
      }
    }
    return names;
  }

  /// The callbacks of [operations], operation by operation, then the
  /// document's webhooks (3.1, 3.2), in document order: their names
  /// claimed, their types not yet lowered.
  List<(HookIR, Node, List<Node>)> collectHooks(
    List<(OperationIR, Node, List<Node>)> operations,
  ) {
    // Each one's method, callback expression or webhook name, Operation
    // Object, Path Item layers, and a callback's name and operation.
    final callbacks =
        <(String, String, Node, List<Node>, (String, OperationIR)?)>[];
    for (final (owner, op, _) in operations) {
      final node = op.member('callbacks');
      if (node == null) continue;
      final m = node.map;
      if (m == null) {
        throw GenerateError(node.at, 'callbacks must be an object');
      }
      for (final name in m.keys) {
        final callback = _deref(node.child(name), 'a callback');
        for (final expression in callback.map!.keys) {
          // An extension, not an expression.
          if (expression.startsWith('x-')) continue;
          final layers = _pathItem(callback.child(expression));
          for (final (method, hook) in _operationsOf(layers)) {
            _checkId(
              hook,
              _described(node.child(name).child(expression), method),
            );
            callbacks.add((method, expression, hook, layers, (name, owner)));
          }
        }
      }
    }
    final webhooks =
        <(String, String, Node, List<Node>, (String, OperationIR)?)>[];
    // No field of 3.0.
    final node = _document.version.isJsonSchema
        ? _document.root.member('webhooks')
        : null;
    if (node != null) {
      final m = node.map;
      if (m == null) throw GenerateError(node.at, 'webhooks must be an object');
      // Every key is a name, `x-` ones too.
      for (final name in m.keys) {
        final layers = _pathItem(node.child(name));
        for (final (method, hook) in _operationsOf(layers)) {
          _checkId(hook, _described(node.child(name), method));
          webhooks.add((method, name, hook, layers, null));
        }
      }
    }
    final out = <(HookIR, Node, List<Node>)>[];
    for (final (found, word) in [
      (callbacks, 'Callback'),
      (webhooks, 'Webhook'),
    ]) {
      final bases = [
        for (final (method, target, op, _, callback) in found)
          camelCase(
            _raw(op, switch (callback) {
              (final name, final owner) =>
                '${method.toLowerCase()} ${owner.member} $name',
              null => '${method.toLowerCase()} $target',
            }),
          ),
      ];
      final names = _names([
        for (final (method, target, op, _, _) in found) (method, target, op.at),
      ], bases);
      for (var i = 0; i < found.length; i++) {
        final (method, target, op, layers, callback) = found[i];
        final pascal = pascalCase(names[i]);
        final m = op.map!;
        final summary = m['summary'];
        final description = m['description'];
        final ir = HookIR(
          method: _display(method),
          target: target,
          at: op.at,
          member: names[i],
          className: types.allocate('$pascal$word'),
          responseName: types.allocate('$pascal${word}Response'),
          doc: Doc(
            title: summary is String ? summary : null,
            description: description is String ? description : null,
            deprecated: m['deprecated'] == true,
          ),
          callback: callback,
        );
        out.add((ir, op, layers));
      }
    }
    return out;
  }

  /// The response variants' names of [hooks], claimed after every
  /// operation's results'.
  void claimResponseNames(List<(HookIR, Node, List<Node>)> hooks) {
    for (final (ir, op, _) in hooks) {
      final m = op.member('responses')?.map;
      _hookStatuses[ir] = [
        if (m != null)
          for (final status in m.keys)
            if (!status.startsWith('x-'))
              (
                status,
                types.allocate(
                  '${ir.responseName}'
                  '${status == 'default' ? 'Default' : status.toUpperCase()}',
                ),
              ),
      ];
    }
  }

  final Map<HookIR, List<(String, String)>> _hookStatuses = {};

  /// Names a webhook's or callback's members take, which its parameters
  /// must not.
  static const _hookMembers = {'body', 'fromRawRequest'};

  /// Names a webhook's or callback's response variant's members take,
  /// which its headers must not.
  static const _hookVariantMembers = {
    'statusCode', 'body', 'contentType', 'toRawResponse', //
  };

  /// Lowers the parameters, body and responses of [hook], the operation
  /// [op] of the Path Item [layers].
  void readHook(HookIR hook, Node op, List<Node> layers) {
    hook.params.addAll(
      _readParams(
        op,
        layers,
        NameAllocator(_hookMembers),
        View.read,
        hook.className,
      ),
    );
    // The API sends a body on any method: GET and HEAD keep it, but in 3.0
    // (whose hooks are callbacks), which has consumers ignore it there.
    final raw = op.member('requestBody');
    if (raw != null &&
        (_document.version.isJsonSchema || !_getOrHead(hook.method))) {
      final body = _deref(raw, 'a request body');
      final content = _bodyContent(body);
      final required = _boolean(body, 'required');
      final description = _refDescription(raw) ?? body.map!['description'];
      final media = _content(
        content,
        _Side.hookRequest,
        '${hook.className}Body',
      );
      if (media.isNotEmpty) {
        final type = _oneType(media, content, 'body');
        hook.body = ReceivedBodyIR(
          required: required,
          media: media,
          type: required ? type : type.asNullable,
          doc: Doc(description: description is String ? description : null),
        );
      }
    }
    final rs = _responsesOf(op);
    if (rs == null) return;
    for (final (status, variant) in _hookStatuses[hook]!) {
      final r = _deref(rs.child(status), 'a response');
      // As for an operation, HTTP sends these without content.
      final content = hook.method == 'HEAD' || _bodiless.contains(status)
          ? null
          : r.member('content');
      final description =
          _refDescription(rs.child(status)) ?? r.map!['description'];
      hook.responses.add(
        HookResponseIR(
          status: status,
          variant: variant,
          doc: Doc(description: description is String ? description : null),
          body: content == null
              ? null
              : _sentBody(
                  content,
                  _Side.hookResponse,
                  required: true,
                  doc: Doc.none,
                  hint: '${variant}Body',
                  union: '${variant}Content',
                  at: r.at,
                ),
          headers: _headers(
            r,
            variant,
            view: View.write,
            reserved: _hookVariantMembers,
          ),
        ),
      );
    }
  }

  /// [method] as an operation's is written: a fixed field's in capitals.
  static String _display(String method) =>
      _methods.contains(method) || method == 'query'
      ? method.toUpperCase()
      : method;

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
    final content = _deref(node, 'a response').member('content');
    if (content == null) return false;
    final m = content.map;
    if (m == null) throw GenerateError(content.at, 'content must be an object');
    return m.isNotEmpty;
  }

  final Map<OperationIR, List<(String, String)>> _statuses = {};

  static String _quote(String s) => '"${s.replaceAll('"', r'\"')}"';

  static String _methodPath(String method, String path) {
    final parts = <String>[method.toLowerCase()];
    for (final segment in path.split('/')) {
      if (segment.isEmpty) continue;
      final param = _segmentTemplate.firstMatch(segment);
      if (param != null) {
        parts.add('By ${param[1]}');
      } else {
        parts.add(segment);
      }
    }
    return parts.join(' ');
  }

  /// The Path Item at [node], and those its `$ref`s refer to.
  List<Node> _pathItem(Node node) {
    final layers = <Node>[];
    var current = node;
    final seen = <String>{};
    while (true) {
      final m = current.map;
      if (m == null) {
        throw GenerateError(current.at, 'a path item must be an object');
      }
      layers.add(current);
      final ref = m[r'$ref'];
      if (ref is! String) break;
      if (!seen.add(current.key)) {
        throw GenerateError(current.at, r'the $ref refers to itself');
      }
      current = _document.resolve(current, ref);
    }
    // A field in two layers is undefined.
    for (var i = 0; i < layers.length; i++) {
      for (var j = i + 1; j < layers.length; j++) {
        for (final key in layers[i].map!.keys) {
          if (key == r'$ref' ||
              key == 'summary' ||
              key == 'description' ||
              key.startsWith('x-')) {
            continue;
          }
          if (layers[j].map!.containsKey(key)) {
            throw GenerateError(
              layers[i].child(key).at,
              '$key is both next to \$ref and in the Path Item it refers to; '
              'OpenAPI leaves which one applies undefined',
            );
          }
        }
      }
    }
    return layers;
  }

  /// Where the Path Item at [item], as it is written (a `$ref` or not),
  /// describes its operation of [method] (as [_operationsOf] gives it).
  Node _described(Node item, String method) =>
      _methods.contains(method) || method == 'query'
      ? item.child(method)
      : item.child('additionalOperations').child(method);

  Iterable<(String, Node)> _operationsOf(List<Node> layers) sync* {
    for (final method in [..._methods, if (_v32) 'query']) {
      for (final layer in layers) {
        final op = layer.member(method);
        if (op == null) continue;
        if (op.map == null) {
          throw GenerateError(op.at, 'an operation must be an object');
        }
        yield (method, op);
      }
    }
    if (!_v32) return;
    for (final layer in layers) {
      final extra = layer.member('additionalOperations');
      if (extra == null) continue;
      final m = extra.map;
      if (m == null) {
        throw GenerateError(extra.at, 'additionalOperations must be an object');
      }
      for (final method in m.keys) {
        // The method sent is the key as written, so `Patch` is another
        // method; `patch` and `PATCH` are the Path Item's field.
        final field = [
          ..._methods,
          'query',
        ].where((f) => method == f || method == f.toUpperCase()).firstOrNull;
        if (field != null) {
          throw GenerateError(
            extra.child(method).at,
            '$method is the Path Item\'s $field field, so '
            'additionalOperations must not have it',
          );
        }
        final op = extra.child(method);
        if (op.map == null) {
          throw GenerateError(op.at, 'an operation must be an object');
        }
        yield (method, op);
      }
    }
  }

  /// Lowers [ir]'s parameters, body and responses, and reads its servers.
  void read(OperationIR ir, Node op, List<Node> layers) {
    _params(ir, op, layers);
    _body(ir, op);
    _responses(ir, op);
    if (_serversOf(op, layers) case final servers?) {
      ir.servers.addAll(_serverList(servers));
    }
  }

  /// The `servers` that serve the operation [op] in place of the
  /// document's: its own, or else its path item's (in [layers]); an empty
  /// array is read as absent.
  Node? _serversOf(Node op, List<Node> layers) {
    for (final owner in [op, ...layers]) {
      final servers = owner.member('servers');
      if (servers == null) continue;
      final list = servers.list;
      if (list == null) {
        throw GenerateError(servers.at, 'servers must be an array');
      }
      if (list.isNotEmpty) return servers;
    }
    return null;
  }

  Node _deref(Node node, String what) {
    var current = node;
    final seen = <String>{};
    while (true) {
      final m = current.map;
      if (m == null) throw GenerateError(current.at, '$what must be an object');
      final ref = m[r'$ref'];
      if (ref is! String) return current;
      if (!seen.add(current.key)) {
        throw GenerateError(current.at, r'the $ref refers to itself');
      }
      current = _document.resolve(current, ref);
    }
  }

  /// The `description` next to a `$ref` (3.1, 3.2), which replaces the
  /// referenced one's.
  String? _refDescription(Node node) {
    if (!_document.version.isJsonSchema) return null;
    final m = node.map;
    if (m == null || m[r'$ref'] == null) return null;
    final d = m['description'];
    return d is String ? d : null;
  }

  bool _boolean(Node owner, String key) =>
      _field<bool>(owner, key, 'a boolean') ?? false;

  /// The value of [key] in [owner] where it is a [T] ([kind]), `null` where
  /// it is absent; an error where it is of another kind.
  T? _field<T extends Object>(Node owner, String key, String kind) {
    final v = owner.map?[key];
    if (v == null) return null;
    if (v is! T) throw GenerateError(owner.child(key).at, '$key must be $kind');
    return v;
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
  /// [path] by name, and where it is `null` (a webhook's or callback's,
  /// which no path holds) are left out.
  List<ParamIR> _readParams(
    Node op,
    List<Node> layers,
    NameAllocator members,
    View view,
    String hint, {
    Map<String, ParamIR>? path,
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
        final p = _deref(written, 'a parameter');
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
        'path' when path != null => ParamIn.path,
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
      final required = location == ParamIn.path || _boolean(p, 'required');
      var (type, form) = _paramType(p, view, '$hint${pascalCase(name)}');
      if (!required) type = type.asNullable;
      final style =
          _field<String>(p, 'style', 'a string') ??
          switch (location) {
            ParamIn.query || ParamIn.cookie || ParamIn.querystring => 'form',
            ParamIn.path || ParamIn.header => 'simple',
          };
      final explode =
          _field<bool>(p, 'explode', 'a boolean') ??
          (style == 'form' || style == 'cookie');
      final description = _refDescription(written) ?? m['description'];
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
            _boolean(p, 'allowReserved') &&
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
      if (location == ParamIn.path) path![name] = param;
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
    final (schema, content) = _schemaOrContent(p, 'a parameter');
    if (schema != null) {
      return (lowering.lower(analyzer.analyze(schema), view, hint), null);
    }
    final (mediaType, media) = content!;
    final s = media.member('schema');
    // Read where it is not the type too, so that its errors and the keywords
    // it ignores are reported.
    final read = s == null ? null : analyzer.analyze(s);
    if (mediaKind(mediaType) == MediaKind.form && read != null) {
      return (lowering.lower(read, view, hint), _encoding(media));
    }
    // The call passes the serialized text.
    return (const PrimType(Prim.string), null);
  }

  void _body(OperationIR ir, Node op) {
    final raw = op.member('requestBody');
    if (raw == null) return;
    final body = _deref(raw, 'a request body');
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
    final description = _refDescription(raw) ?? body.map!['description'];
    ir.body = _sentBody(
      content,
      _Side.request,
      required: _boolean(body, 'required'),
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
      _checkMediaType(content, mediaType);
      final media = _v32
          ? _deref(content.child(mediaType), 'a media type')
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
            (prefixTypes, itemType) = _positionalTypes(media);
          } else if (kind == MediaKind.multipart) {
            if (_v32) _positionalTypes(media);
            type = lowering.lowerMultipart(read, view, hint);
            // In 3.1 and 3.2 a multipart/form-data field whose encoding
            // states style, explode or allowReserved is serialized in its
            // style, its contentType ignored.
            if (_document.version.isJsonSchema &&
                essence(mediaType) == 'multipart/form-data') {
              encoding = _encoding(media, styledOnly: true);
            }
            partTypes = {
              for (final MapEntry(:key, :value) in _partTypes(media).entries)
                if (!encoding.containsKey(key)) key: value,
            };
          } else {
            type = lowering.lower(read, view, hint);
            encoding = _encoding(media);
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

  /// The media types a 3.2 multipart [media]'s `prefixEncoding` names by
  /// position (`null` where an entry names none) and its `itemEncoding`
  /// names for the parts past them, each where it is one media type, not a
  /// range or a list ([_partType]); `encoding` beside either is an error,
  /// as OpenAPI says it must not be present.
  (List<String?>, String?) _positionalTypes(Node media) {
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

  /// The media type an Encoding Object [v]'s `contentType` names, where it
  /// is one, not a range (`image/*`) or a list (`image/png, image/gif`).
  String? _partType(Node v) {
    final type = _field<String>(v, 'contentType', 'a string');
    if (type == null) return null;
    final types = type.split(',');
    if (!types.every(isMediaType)) {
      throw GenerateError(
        v.child('contentType').at,
        'not a list of media types',
      );
    }
    return types.length == 1 && !essence(type).contains('*')
        ? type.trim()
        : null;
  }

  /// Throws where the key [mediaType] of [content] is not a media type.
  void _checkMediaType(Node content, String mediaType) {
    if (!isMediaType(mediaType)) {
      throw GenerateError(content.child(mediaType).at, 'not a media type');
    }
  }

  /// The encoding objects of [media], by property.
  Map<String, Node> _encodings(Node media) {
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

  /// A form's encoding of each property its `encoding` names; where
  /// [styledOnly], of each whose encoding states `style`, `explode` or
  /// `allowReserved`.
  Map<String, FieldEncoding> _encoding(Node media, {bool styledOnly = false}) {
    final out = <String, FieldEncoding>{};
    for (final MapEntry(:key, value: v) in _encodings(media).entries) {
      if (styledOnly &&
          v.member('style') == null &&
          v.member('explode') == null &&
          v.member('allowReserved') == null) {
        continue;
      }
      final style = _field<String>(v, 'style', 'a string') ?? 'form';
      final explode =
          _field<bool>(v, 'explode', 'a boolean') ?? style == 'form';
      out[key] = (style, explode, _boolean(v, 'allowReserved'));
    }
    return out;
  }

  /// The media type of each multipart property's parts, where its encoding
  /// names one: not a range (`image/*`) or a list (`image/png, image/gif`).
  Map<String, String> _partTypes(Node media) => {
    for (final MapEntry(:key, value: v) in _encodings(media).entries)
      key: ?_partType(v),
  };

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
      final r = _deref(rs.child(status), 'a response');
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
          _refDescription(rs.child(status)) ?? r.map!['description'];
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
      final h = _deref(written, 'a header');
      final (schema, content) = _schemaOrContent(h, 'a header');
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
      final description = _refDescription(written) ?? hm['description'];
      // Its schema's default and constraints are noted too.
      final noted = schema == null ? Doc.none : analyzer.analyze(schema).noted;
      out.add(
        HeaderIR(
          header: header,
          name: memberName(header, names),
          type: type,
          required: _boolean(h, 'required'),
          explode: _boolean(h, 'explode'),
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

  /// The `schema` of [owner], a parameter or header ([what]), or else the
  /// media type and Media Type Object of its `content`, which must have
  /// exactly one; it must have one of the two.
  (Node?, (String, Node)?) _schemaOrContent(Node owner, String what) {
    final schema = owner.member('schema');
    final content = owner.member('content');
    if (schema == null && content == null) {
      throw GenerateError(owner.at, '$what must have schema or content');
    }
    if (schema != null) return (schema, null);
    final c = content!.map;
    if (c == null) throw GenerateError(content.at, 'content must be an object');
    if (c.length != 1) {
      throw GenerateError(
        content.at,
        "$what's content must have exactly one media type",
      );
    }
    final mediaType = c.keys.single;
    _checkMediaType(content, mediaType);
    return (
      null,
      (mediaType, _deref(content.child(mediaType), 'a media type')),
    );
  }

  /// The document's `servers`: without them, or with none, one whose URL is
  /// `/`, as OpenAPI says.
  List<ServerIR> servers() {
    final s = _document.root.member('servers');
    final list = s == null ? const <ServerIR>[] : _serverList(s);
    return list.isEmpty ? [ServerIR('server1', '/', null, const [])] : list;
  }

  /// The servers of the `servers` array [s].
  List<ServerIR> _serverList(Node s) {
    final list = s.list;
    if (list == null) throw GenerateError(s.at, 'servers must be an array');
    final out = <ServerIR>[];
    for (var i = 0; i < list.length; i++) {
      final server = s.child('$i');
      final m = server.map;
      if (m == null) {
        throw GenerateError(server.at, 'a server must be an object');
      }
      final url = m['url'];
      if (url is! String) {
        throw GenerateError(server.at, 'a server must have a url');
      }
      final description = m['description'];
      final variables = <(String, String, String?, List<String>?)>[];
      final vars = m['variables'];
      final varNames = NameAllocator();
      if (vars is Map<String, Object?>) {
        final at = server.child('variables');
        for (final entry in vars.entries) {
          final v = entry.value;
          final variable = at.child(entry.key);
          if (v is! Map<String, Object?>) {
            throw GenerateError(
              variable.at,
              'a server variable must be an object',
            );
          }
          if (!v.containsKey('default')) {
            throw GenerateError(
              variable.at,
              'a server variable must have a default',
            );
          }
          final d = v['default'];
          if (d is! String) {
            throw GenerateError(
              variable.child('default').at,
              'default must be a string',
            );
          }
          final e = v['enum'];
          variables.add((
            entry.key,
            memberName(entry.key, varNames),
            d,
            // Only the strings it lists are values of the variable.
            e is List<Object?>
                ? [
                    for (final x in e)
                      if (x is String) x,
                  ]
                : null,
          ));
        }
      }
      // A name in braces variables does not have has no default: OpenAPI
      // does not require it there, so its value is the caller's.
      for (final match in serverVariable.allMatches(url)) {
        final raw = match[1]!;
        if (!variables.any((v) => v.$1 == raw)) {
          variables.add((raw, memberName(raw, varNames), null, null));
        }
      }
      out.add(
        ServerIR(
          'server${i + 1}',
          url,
          description is String ? description : null,
          variables,
        ),
      );
    }
    return out;
  }
}
