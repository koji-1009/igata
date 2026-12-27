// The igata runtime: one IgataHttpFetch function, schema-typed operations and the
// clients that send them. It imports only dart: libraries, so it runs wherever
// Dart does (VM, AOT, web, Flutter).
//
// `igata init` (and `igata generate`, when the file is missing) writes a copy
// of this file into your project. The generated operations need the runtime
// version below; refresh the copy with `igata init --force` after upgrading
// igata.

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// The runtime protocol the generated operations are written against.
///
/// Generated code refers to this constant, so a copy of an incompatible
/// runtime fails at compile time instead of behaving differently.
const int igataRuntimeVersion1 = 1;

/// Sends one request and returns its response.
///
/// Every HTTP library can provide one: see the adapters `igata init -a`
/// writes (`dart:io`, `package:http`, `package:dio`). Wrap it to add
/// authentication, retries or logging.
typedef IgataHttpFetch = Future<IgataRawResponse> Function(
  IgataRawRequest request,
);

/// A request built by an operation.
final class const IgataRawRequest({
  /// The method, as the document writes it (`GET`, `POST`, `COPY`).
  required final String method,

  /// The URL; relative (path and query only) when the client has no base URL.
  required final Uri url,

  /// Header names in lower case.
  final Map<String, String> headers = const {},

  /// The encoded body; `null` sends none.
  final Uint8List? body,

  /// The body as a stream, sent in place of [body]: the body of a
  /// [IgataBinaryContent.stream], or a multipart body with a part of one, its
  /// length in `content-length` where it is known. It can be read once.
  final Stream<List<int>>? bodyStream,

  /// Whether the response's body is to be returned as it arrives, as
  /// [IgataRawResponse.bodyStream]: an operation that reads its response as a
  /// stream (`text/event-stream`, JSON Lines) asks for it.
  final bool streamResponse = false,

  /// What the client passes to its [IgataHttpFetch] with the request
  /// ([IgataClient.withContext]): a Dio `CancelToken`, a timeout, a trace ID.
  /// The runtime does not read it.
  final Object? context,
}) {
  /// A copy with other values: one left out is kept, and a [body],
  /// [bodyStream] or [context] of `null` is none. As [bodyStream] is sent in
  /// place of [body], `copyWith(body: bytes, bodyStream: null)` sends the
  /// bytes of a stream read.
  IgataRawRequest Function({
    String? method,
    Uri? url,
    Map<String, String>? headers,
    Uint8List? body,
    Stream<List<int>>? bodyStream,
    bool? streamResponse,
    Object? context,
  })
  get copyWith => _copyWith;

  /// [copyWith], whose type has no [_keep]: what it is given where a value
  /// is left out.
  IgataRawRequest _copyWith({
    String? method,
    Uri? url,
    Map<String, String>? headers,
    Object? body = _keep,
    Object? bodyStream = _keep,
    bool? streamResponse,
    Object? context = _keep,
  }) => IgataRawRequest(
    method: method ?? this.method,
    url: url ?? this.url,
    headers: headers ?? this.headers,
    body: identical(body, _keep) ? this.body : body as Uint8List?,
    bodyStream: identical(bodyStream, _keep)
        ? this.bodyStream
        : bodyStream as Stream<List<int>>?,
    streamResponse: streamResponse ?? this.streamResponse,
    context: identical(context, _keep) ? this.context : context,
  );

  @override
  String toString() => 'IgataRawRequest($method $url)';
}

/// A response, as an IgataHttpFetch returns it. Header names are compared in
/// lower case.
final class IgataRawResponse({
  /// The status code.
  required final int statusCode,
  Map<String, List<String>> headers = const {},
  Uint8List? body,

  /// The body as it arrives, in place of [body], where the request asked
  /// for it ([IgataRawRequest.streamResponse]). It can be read once.
  final Stream<List<int>>? bodyStream,
}) {
  /// The headers, by lower-case name; a header sent several times has several values.
  final Map<String, List<String>> headers = {
    for (final entry in headers.entries) entry.key.toLowerCase(): entry.value,
  };

  /// The body's bytes; empty when there is none, or when it is in
  /// [bodyStream].
  final Uint8List body = body ?? Uint8List(0);

  /// The values of a header joined with `, `, or `null` when it was not sent.
  /// Those of `set-cookie`, which hold commas, are lines of their own.
  String? header(String name) {
    final key = name.toLowerCase();
    final values = headers[key];
    if (values == null || values.isEmpty) return null;
    return values.join(key == 'set-cookie' ? '\n' : ', ');
  }

  /// The media type of the body (`content-type`), or `null`.
  String? get contentType => header('content-type');

  @override
  String toString() =>
      'IgataRawResponse($statusCode, '
      '${bodyStream == null ? '${body.length} bytes' : 'stream'})';
}

/// An operation of the API whose schema is [TSchema], with the result [R].
///
/// Generated operations implement it through their schema's sealed base
/// class, so a client of one schema cannot send another schema's operations.
abstract interface class IgataOperation<TSchema, R> {
  /// The method (`GET`, `POST`, …).
  String get method;

  /// The path's segments, each percent-encoded.
  List<String> get pathSegments;

  /// The query parameters, decoded, in the order they are sent.
  Map<String, List<String>> get queryParametersAll;

  /// The request for [baseUrl] (a relative URL when it is `null`).
  IgataRawRequest toRawRequest(Uri? baseUrl);

  /// The result for [response]: one variant per documented status.
  R decodeResponse(IgataRawResponse response);

  /// Whether [decodeResponse] reads [response]'s body as a stream, as it
  /// arrives ([IgataRawResponse.bodyStream]); where it does not, a client reads a
  /// body stream whole first.
  bool readsStream(IgataRawResponse response);
}

/// An operation of a safe method (GET, HEAD, OPTIONS, TRACE, QUERY).
abstract interface class IgataQueryOperation<TSchema, R>
    implements IgataOperation<TSchema, R>;

/// An operation of any other method.
abstract interface class IgataMutationOperation<TSchema, R>
    implements IgataOperation<TSchema, R>;

/// The send of a client, which [IgataClient.withSend] wraps: it sends one
/// operation and returns its result.
typedef IgataSend<TSchema> = Future<R> Function<R>(
  IgataOperation<TSchema, R> operation,
);

/// Sends the operations of the schema [TSchema].
///
/// The generated operations name it for their schema as `<Name>Client`
/// (`ApiClient` = `IgataClient<ApiSchema>`), whose extension has a method
/// for each operation. Its `with` methods return a client that sends
/// otherwise: each keeps what the others set.
sealed class IgataClient<TSchema> {
  const new _();

  /// A client that sends the requests through [fetch], their URLs under
  /// [baseUrl] (its path kept), or relative where it is `null` (a Dio with
  /// its own `baseUrl`).
  const factory({Uri? baseUrl, required IgataHttpFetch fetch}) =
      _HttpClient<TSchema>;

  /// A client that answers each operation with [handler], without HTTP.
  ///
  /// [handler] receives the operation as the schema's sealed type, so a
  /// `switch` over it is checked for exhaustiveness. It returns the
  /// operation's result, or an [IgataRawResponse] that the operation decodes.
  /// [withFetch], [withHeaders] and [withContext] return it as it is;
  /// [withSend] wraps it.
  const factory fake(FutureOr<Object?> Function(TSchema operation) handler) =
      _FakeClient<TSchema>;

  /// The URL the operations' paths are appended to, or `null`: relative
  /// URLs, or an [IgataClient.fake] client.
  Uri? get baseUrl;

  /// Sends [operation] and returns its result.
  Future<R> send<R>(IgataOperation<TSchema, R> operation);

  /// This client sending through the [IgataHttpFetch] [wrap] makes of its own:
  /// to add authentication, retries or logging to some requests.
  IgataClient<TSchema> withFetch(
    IgataHttpFetch Function(IgataHttpFetch next) wrap,
  );

  /// This client sending [headers] (names in any case) with each request,
  /// over the operation's own of the same name; headers of an earlier
  /// [withHeaders] stay but where these name them.
  IgataClient<TSchema> withHeaders(Map<String, String> headers);

  /// This client passing [context] to its [IgataHttpFetch] with each request,
  /// as [IgataRawRequest.context], in place of an earlier [withContext]'s;
  /// `null` passes none.
  IgataClient<TSchema> withContext(Object? context);

  /// This client sending each operation through the send [wrap] makes of
  /// its own: to retry the [IgataQueryOperation]s, or to cache results by the
  /// operation, which is equal by its fields. The other `with` methods keep
  /// it.
  IgataClient<TSchema> withSend(
    IgataSend<TSchema> Function(IgataSend<TSchema> next) wrap,
  ) => _WrappedClient(this, wrap);
}

/// A client that sends through an [IgataHttpFetch].
final class _HttpClient<TSchema> extends IgataClient<TSchema> {
  const new({Uri? baseUrl, required IgataHttpFetch fetch})
    : this._(baseUrl, fetch, const {}, null);

  const new _(this.baseUrl, this._fetch, this._headers, this._context)
    : super._();

  @override
  final Uri? baseUrl;

  final IgataHttpFetch _fetch;

  /// The headers of [withHeaders], by lower-case name.
  final Map<String, String> _headers;

  final Object? _context;

  @override
  Future<R> send<R>(IgataOperation<TSchema, R> operation) async {
    var request = operation.toRawRequest(baseUrl);
    if (_headers.isNotEmpty || _context != null) {
      request = request.copyWith(
        headers: {...request.headers, ..._headers},
        context: _context,
      );
    }
    final response = await _fetch(request);
    return operation.decodeResponse(await _readable(operation, response));
  }

  _HttpClient<TSchema> _with({
    IgataHttpFetch? fetch,
    Map<String, String>? headers,
    Object? context = _keep,
  }) => _HttpClient._(
    baseUrl,
    fetch ?? _fetch,
    headers ?? _headers,
    identical(context, _keep) ? _context : context,
  );

  @override
  IgataClient<TSchema> withFetch(
    IgataHttpFetch Function(IgataHttpFetch next) wrap,
  ) => _with(fetch: wrap(_fetch));

  @override
  IgataClient<TSchema> withHeaders(Map<String, String> headers) => _with(
    headers: {
      ..._headers,
      for (final MapEntry(:key, :value) in headers.entries)
        key.toLowerCase(): value,
    },
  );

  @override
  IgataClient<TSchema> withContext(Object? context) => _with(context: context);
}

/// A value a copy keeps: one left out, not `null`. Of a class of its own, it is
/// no value a caller gives, as `const Object()` would be.
const Object _keep = _Keep();

final class const _Keep();

/// A client that answers with a handler, without HTTP.
final class _FakeClient<TSchema> extends IgataClient<TSchema> {
  const new(this._handler) : super._();

  final FutureOr<Object?> Function(TSchema operation) _handler;

  @override
  Uri? get baseUrl => null;

  @override
  Future<R> send<R>(IgataOperation<TSchema, R> operation) async {
    final answer = await _handler(operation as TSchema);
    if (answer is R) return answer;
    if (answer is IgataRawResponse) {
      return operation.decodeResponse(await _readable(operation, answer));
    }
    throw StateError(
      'IgataClient.fake: the handler answered $operation '
      'with ${answer.runtimeType}, not its result or an IgataRawResponse',
    );
  }

  @override
  IgataClient<TSchema> withFetch(
    IgataHttpFetch Function(IgataHttpFetch next) wrap,
  ) => this;

  @override
  IgataClient<TSchema> withHeaders(Map<String, String> headers) => this;

  @override
  IgataClient<TSchema> withContext(Object? context) => this;
}

/// A client whose send another wraps.
final class _WrappedClient<TSchema> extends IgataClient<TSchema> {
  new(this._inner, this._wrap) : super._();

  final IgataClient<TSchema> _inner;

  final IgataSend<TSchema> Function(IgataSend<TSchema> next) _wrap;

  late final IgataSend<TSchema> _send = _wrap(_inner.send);

  @override
  Uri? get baseUrl => _inner.baseUrl;

  @override
  Future<R> send<R>(IgataOperation<TSchema, R> operation) => _send(operation);

  @override
  IgataClient<TSchema> withFetch(
    IgataHttpFetch Function(IgataHttpFetch next) wrap,
  ) => _WrappedClient(_inner.withFetch(wrap), _wrap);

  @override
  IgataClient<TSchema> withHeaders(Map<String, String> headers) =>
      _WrappedClient(_inner.withHeaders(headers), _wrap);

  @override
  IgataClient<TSchema> withContext(Object? context) =>
      _WrappedClient(_inner.withContext(context), _wrap);
}

/// [response], its body stream read whole where [operation] does not read
/// it as a stream.
Future<IgataRawResponse> _readable(
  IgataOperation<Object?, Object?> operation,
  IgataRawResponse response,
) async {
  final stream = response.bodyStream;
  if (stream == null || operation.readsStream(response)) return response;
  final bytes = BytesBuilder(copy: false);
  await stream.forEach(bytes.add);
  return IgataRawResponse(
    statusCode: response.statusCode,
    headers: response.headers,
    body: bytes.takeBytes(),
  );
}

/// The result of an operation: each generated `<Op>Result` implements it,
/// [T] the data of its documented 2xx responses.
abstract interface class IgataResult<T> {
  /// The response.
  IgataRawResponse get response;

  /// The status code.
  int get status;

  /// The data of a documented 2xx response; throws [IgataStatusException]
  /// for any other.
  T get dataOrThrow;
}

/// The result of an operation whose documented 2xx responses have data:
/// [T] is not `void`, `Never` or `Null`.
abstract interface class IgataDataResult<T> implements IgataResult<T> {
  /// The data of a documented 2xx response, or `null` for any other.
  T? get dataOrNull;
}

/// [IgataResult.dataOrThrow] of a result to come.
extension IgataResultFutureX<T> on Future<IgataResult<T>> {
  /// The result's [IgataResult.dataOrThrow].
  Future<T> get dataOrThrow async => (await this).dataOrThrow;
}

/// [IgataDataResult.dataOrNull] of a result to come.
extension IgataDataResultFutureX<T> on Future<IgataDataResult<T>> {
  /// The result's [IgataDataResult.dataOrNull].
  Future<T?> get dataOrNull async => (await this).dataOrNull;
}

/// A result [IgataResult.dataOrThrow] throws for: each generated
/// `<Op>ResultOther` implements it, every variant but the documented 2xx
/// ones. So `result is! IgataOtherResult` is whether `dataOrThrow` returns,
/// whatever the operation.
abstract interface class IgataOtherResult {
  /// The response.
  IgataRawResponse get response;

  /// The status code.
  int get status;
}

/// A result whose status [IgataStatusException.result] does not give the data
/// asked for (`dataOrThrow`).
final class const IgataStatusException<R extends IgataOtherResult>(
  /// The result, one of the operation's others.
  final R result,
) implements Exception {
  /// The response.
  IgataRawResponse get response => result.response;

  /// The status code.
  int get statusCode => response.statusCode;

  @override
  String toString() => 'IgataStatusException: status $statusCode';
}

/// A response body that cannot be read as the document says: JSON that does
/// not parse, or a value its type does not admit.
final class const IgataResponseBodyException(
  /// The response.
  final IgataRawResponse response,

  /// What went wrong.
  final String message, [

  /// The underlying error (a [FormatException]), if any.
  final Object? cause,
]) implements Exception {
  @override
  String toString() =>
      'IgataResponseBodyException (status ${response.statusCode}): $message';
}

/// A response header that cannot be read as the document says: one it
/// requires that the response does not have, or a text its type does not
/// admit.
final class const IgataResponseHeaderException(
  /// The response.
  final IgataRawResponse response,

  /// The header's name, as the document writes it.
  final String header,

  /// What went wrong.
  final String message, [

  /// The underlying error (a [FormatException]), if any.
  final Object? cause,
]) implements Exception {
  @override
  String toString() =>
      'IgataResponseHeaderException (status ${response.statusCode}, $header): '
      '$message';
}

/// A path parameter the URL cannot carry: `""`, `.` or `..`, which would
/// reach another endpoint. Thrown before anything is sent.
final class IgataPathParameterError(
  /// The parameter's name in the path template.
  final String parameter,
  Object? value,
) extends ArgumentError {
  this
    : super.value(
        value,
        parameter,
        'path parameter $parameter would change the path',
      );
}

// ---------------------------------------------------------------------------
// URLs
// ---------------------------------------------------------------------------

/// The URL of [pathSegments] (each percent-encoded) and [query] (encoded,
/// without `?`) under [baseUri], whose path and query are kept; a relative
/// URL when [baseUri] is `null` or relative itself (`/v2`, `//host/v2`).
Uri joinApiUri(Uri? baseUri, List<String> pathSegments, [String query = '']) {
  final path = '/${pathSegments.join('/')}';
  if (baseUri == null) {
    return Uri.parse(query.isEmpty ? path : '$path?$query');
  }
  var basePath = baseUri.path;
  while (basePath.endsWith('/')) {
    basePath = basePath.substring(0, basePath.length - 1);
  }
  final queries = [
    if (baseUri.hasQuery && baseUri.query.isNotEmpty) baseUri.query,
    if (query.isNotEmpty) query,
  ];
  final origin = [
    if (baseUri.hasScheme) '${baseUri.scheme}:',
    if (baseUri.hasAuthority) '//${baseUri.authority}',
  ].join();
  final text =
      '$origin$basePath$path${queries.isEmpty ? '' : '?${queries.join('&')}'}';
  return Uri.parse(text);
}

/// Percent-encodes a value for a URL as RFC 6570 does: every character but
/// the unreserved ones (`-._~`, letters and digits). Where [kept] has RFC
/// 3986 reserved characters, which a parameter's `allowReserved` sends as
/// they are, those are kept, and so are percent-encoded triples (`%2F`), as
/// RFC 6570's reserved expansion keeps them.
String igataEncode(String text, {Set<String> kept = const {}}) {
  if (kept.isEmpty) {
    // encodeURIComponent keeps `!*'()` too, which RFC 6570 encodes.
    return Uri.encodeComponent(text).replaceAllMapped(
      _subDelims,
      (m) => '%${m[0]!.codeUnitAt(0).toRadixString(16).toUpperCase()}',
    );
  }
  return text.splitMapJoin(
    _triple,
    onMatch: (m) => m[0]!,
    onNonMatch: (part) => [
      for (final rune in part.runes)
        if (String.fromCharCode(rune) case final char when kept.contains(char))
          char
        else
          Uri.encodeComponent(String.fromCharCode(rune)),
    ].join(),
  );
}

final RegExp _triple = RegExp('%[0-9A-Fa-f]{2}');

final RegExp _subDelims = RegExp("[!*'()]");

/// The reserved characters `allowReserved` keeps in a query or a form: not
/// `#`, which ends a query, `[` and `]`, which it may not hold, nor `&`, `=`
/// and `+`, which a form reads, as OpenAPI says applications still encode.
const igataQueryReserved = {
  ':', '/', '?', '@', '!', r'$', "'", '(', ')', '*', ',', ';', //
};

/// The reserved characters `allowReserved` keeps in a path (OpenAPI 3.2):
/// not `/`, `?` and `#`, which OpenAPI does not let a path parameter's value
/// hold, nor `[` and `]`, which a path may not.
const igataPathReserved = {
  ':', '@', '!', r'$', '&', "'", '(', ')', '*', '+', ',', ';', '=', //
};

/// The reserved characters `allowReserved` keeps in a form-style cookie
/// (OpenAPI 3.2): not `&` and `=`, which delimit its pairs, nor `;` and `,`,
/// which RFC 6265 does not allow in a cookie's value.
const igataCookieReserved = {
  ':', '/', '?', '#', '[', ']', '@', '!', r'$', "'", '(', ')', '*', '+', //
};

/// A path segment from fixed text and encoded parameter values; `""`, `.`
/// and `..` throw [IgataPathParameterError]. A URL reads `%2e`, which a reserved
/// value keeps, as a dot.
String igataPathSegment(String name, String encoded, Object? value) {
  final dots = encoded.replaceAll(_dot, '.');
  if (dots.isEmpty || dots == '.' || dots == '..') {
    throw IgataPathParameterError(name, value);
  }
  return encoded;
}

final RegExp _dot = RegExp('%2e', caseSensitive: false);

/// A primitive JSON value as parameter text: `true`, `1`, `1.5`, `a`; other
/// values as JSON.
String igataScalar(Object? value) => switch (value) {
  String() => value,
  num() || bool() => '$value',
  _ => jsonEncode(value),
};

/// Serializes a path parameter in `style` (`simple`, `label`, `matrix`), as
/// RFC 6570 expands it: `null`, and an array or object with no item or
/// field that is not `null`, are undefined, which expands to nothing. The
/// segment it is in is checked whole ([igataPathSegment]). With
/// [allowReserved], values keep [igataPathReserved].
String igataPathParameter(
  String name,
  Object? value, {
  String style = 'simple',
  bool explode = false,
  bool allowReserved = false,
}) {
  String enc(Object? v) => igataEncode(
    igataScalar(v),
    kept: allowReserved ? igataPathReserved : const {},
  );
  final key = igataEncode(name);
  return switch (value) {
    null => '',
    List<Object?>() => _join(
      value.where((item) => item != null).toList(),
      enc,
      key,
      style,
      explode,
    ),
    Map<String, Object?>() => _joinObject(
      {
        for (final entry in value.entries)
          if (entry.value != null) entry.key: entry.value,
      },
      enc,
      key,
      style,
      explode,
    ),
    _ => switch (style) {
      'label' => '.${enc(value)}',
      'matrix' => _matrix(key, enc(value)),
      _ => enc(value),
    },
  };
}

/// A matrix pair, `;name=value`, or `;name` where the value is empty, as
/// RFC 6570 writes it.
String _matrix(String name, String value) =>
    value.isEmpty ? ';$name' : ';$name=$value';

String _join(
  List<Object?> items,
  String Function(Object?) enc,
  String name,
  String style,
  bool explode,
) {
  if (items.isEmpty) return '';
  final parts = [for (final item in items) enc(item)];
  return switch (style) {
    'label' => explode ? '.${parts.join('.')}' : '.${parts.join(',')}',
    'matrix' =>
      explode
          ? [for (final p in parts) _matrix(name, p)].join()
          : _matrix(name, parts.join(',')),
    _ => parts.join(','),
  };
}

String _joinObject(
  Map<String, Object?> fields,
  String Function(Object?) enc,
  String name,
  String style,
  bool explode,
) {
  if (fields.isEmpty) return '';
  final pairs = [
    for (final entry in fields.entries)
      (igataEncode(entry.key), enc(entry.value)),
  ];
  final exploded = [for (final (k, v) in pairs) '$k=$v'];
  final flat = [for (final (k, v) in pairs) '$k,$v'];
  return switch (style) {
    'label' => explode ? '.${exploded.join('.')}' : '.${flat.join(',')}',
    'matrix' =>
      explode
          ? [for (final (k, v) in pairs) _matrix(k, v)].join()
          : _matrix(name, flat.join(',')),
    _ => explode ? exploded.join(',') : flat.join(','),
  };
}

/// Adds a query parameter's encoded pairs to [query] in `style` (`form`,
/// `spaceDelimited`, `pipeDelimited`, `deepObject`). `null` adds none, and so
/// does an empty array. With [allowReserved], values keep
/// [igataQueryReserved].
void igataQueryParameter(
  List<(String, String)> query,
  String name,
  Object? value, {
  String style = 'form',
  bool explode = true,
  bool allowReserved = false,
}) {
  if (value == null) return;
  String enc(Object? v) => igataEncode(
    igataScalar(v),
    kept: allowReserved ? igataQueryReserved : const {},
  );
  final key = igataEncode(name);
  final joiner = switch (style) {
    'spaceDelimited' => '%20',
    'pipeDelimited' => '%7C',
    _ => ',',
  };
  switch (value) {
    case List<Object?>():
      final items = [
        for (final item in value)
          if (item != null) enc(item),
      ];
      if (items.isEmpty) return;
      if (explode) {
        for (final item in items) {
          query.add((key, item));
        }
        return;
      }
      query.add((key, items.join(joiner)));
    case Map<String, Object?>():
      final fields = {
        for (final entry in value.entries)
          if (entry.value != null) entry.key: entry.value,
      };
      if (style == 'deepObject') {
        _deepObject(query, key, fields, enc);
        return;
      }
      if (explode) {
        for (final entry in fields.entries) {
          query.add((igataEncode(entry.key), enc(entry.value)));
        }
        return;
      }
      if (fields.isEmpty) return;
      query.add((
        key,
        [
          for (final entry in fields.entries) ...[
            igataEncode(entry.key),
            enc(entry.value),
          ],
        ].join(joiner),
      ));
    default:
      query.add((key, enc(value)));
  }
}

void _deepObject(
  List<(String, String)> query,
  String key,
  Map<String, Object?> fields,
  String Function(Object?) enc,
) {
  for (final entry in fields.entries) {
    final name = '$key%5B${igataEncode(entry.key)}%5D';
    final value = entry.value;
    if (value is Map<String, Object?>) {
      _deepObject(query, name, {
        for (final e in value.entries)
          if (e.value != null) e.key: e.value,
      }, enc);
    } else if (value is List<Object?>) {
      for (final item in value) {
        if (item != null) query.add((name, enc(item)));
      }
    } else {
      query.add((name, enc(value)));
    }
  }
}

/// The encoded pairs of the fields of [value], a form's object: one that
/// [encoding] gives a style, explode and allowReserved as a query parameter
/// of them, an object without them as its JSON, and an array as its items.
/// Another value has none.
List<(String, String)> igataFormPairs(
  Object? value, [
  Map<String, (String, bool, bool)> encoding = const {},
]) {
  final pairs = <(String, String)>[];
  if (value is! Map<String, Object?>) return pairs;
  for (final MapEntry(:key, value: field) in value.entries) {
    if (encoding[key] case (final style, final explode, final allowReserved)) {
      igataQueryParameter(
        pairs,
        key,
        field,
        style: style,
        explode: explode,
        allowReserved: allowReserved,
      );
    } else {
      igataQueryParameter(
        pairs,
        key,
        field is Map<String, Object?> ? igataScalar(field) : field,
      );
    }
  }
  return pairs;
}

/// The query string of encoded pairs, without `?`.
String igataQueryString(List<(String, String)> query) =>
    [for (final (k, v) in query) '$k=$v'].join('&');

/// The decoded parameters of encoded pairs, in order.
Map<String, List<String>> igataQueryParametersAll(
  List<(String, String)> query,
) {
  final all = <String, List<String>>{};
  for (final (k, v) in query) {
    (all[Uri.decodeQueryComponent(k)] ??= []).add(Uri.decodeQueryComponent(v));
  }
  return all;
}

/// A header parameter's text in the simple style; `null` sends none, and so
/// does an array or object without an item or field that is not `null`.
/// Where [encode] (OpenAPI 3.0 and 3.1, whose `simple` style is RFC 6570's),
/// each value and key is percent-encoded; else each is sent as it is, as
/// OpenAPI 3.2 says.
String? igataHeaderParameter(
  Object? value, {
  bool explode = false,
  bool encode = false,
}) {
  String text(Object? v) =>
      encode ? igataEncode(igataScalar(v)) : igataScalar(v);
  String key(String k) => encode ? igataEncode(k) : k;
  final List<String> parts;
  switch (value) {
    case null:
      return null;
    case List<Object?>():
      parts = [
        for (final item in value)
          if (item != null) text(item),
      ];
    case Map<String, Object?>():
      parts = [
        for (final entry in value.entries)
          if (entry.value != null)
            explode
                ? '${key(entry.key)}=${text(entry.value)}'
                : '${key(entry.key)},${text(entry.value)}',
      ];
    default:
      return text(value);
  }
  return parts.isEmpty ? null : parts.join(',');
}

/// Adds a cookie parameter to [cookies], which the `cookie` header joins
/// with `; `: in the `form` style as RFC 6570 serializes it (percent-encoded,
/// an exploded array's or object's pairs joined with `&`), in the `cookie`
/// style as RFC 6265 does (as given, each pair a cookie of its own). With
/// [allowReserved], `form` values keep [igataCookieReserved].
void igataCookieParameter(
  List<String> cookies,
  String name,
  Object? value, {
  String style = 'form',
  bool explode = true,
  bool allowReserved = false,
}) {
  if (value == null) return;
  final form = style == 'form';
  String enc(Object? v) => form
      ? igataEncode(
          igataScalar(v),
          kept: allowReserved ? igataCookieReserved : const {},
        )
      : igataScalar(v);
  String key(String k) => form ? igataEncode(k) : k;
  void add(List<String> pairs) {
    if (form) {
      cookies.add(pairs.join('&'));
    } else {
      cookies.addAll(pairs);
    }
  }

  switch (value) {
    case List<Object?>():
      final items = [
        for (final item in value)
          if (item != null) enc(item),
      ];
      if (items.isEmpty) return;
      add(
        explode
            ? [for (final item in items) '${key(name)}=$item']
            : ['${key(name)}=${items.join(',')}'],
      );
    case Map<String, Object?>():
      final fields = [
        for (final entry in value.entries)
          if (entry.value != null) (key(entry.key), enc(entry.value)),
      ];
      if (fields.isEmpty) return;
      add(
        explode
            ? [for (final (k, v) in fields) '$k=$v']
            : [
                '${key(name)}=${[for (final (k, v) in fields) '$k,$v'].join(',')}',
              ],
      );
    default:
      cookies.add('${key(name)}=${enc(value)}');
  }
}

// ---------------------------------------------------------------------------
// Bodies
// ---------------------------------------------------------------------------

/// The media type without parameters, in lower case:
/// `Text/HTML; charset=utf-8` is `text/html`.
String igataEssence(String mediaType) {
  final semicolon = mediaType.indexOf(';');
  return (semicolon < 0 ? mediaType : mediaType.substring(0, semicolon))
      .trim()
      .toLowerCase();
}

/// Whether [actual] (a response's content-type, or the one to send) is of
/// [documented], a media type or a range (`image/*`, `*/*`). An empty one,
/// as that of a response without a content-type, is of none.
bool igataMediaMatches(String documented, String actual) {
  final d = igataEssence(documented);
  final a = igataEssence(actual);
  if (a.isEmpty) return false;
  if (d == a || d == '*/*') return true;
  if (d.endsWith('/*')) return a.startsWith(d.substring(0, d.length - 1));
  return false;
}

/// The content type to send a body of the [documented] media types as:
/// [given] where one of them is it or covers it, or, where [given] is
/// `null`, [fallback]. Throws [ArgumentError] where there is none: [given]
/// is a range or none of them, or neither is given.
String igataContentType(
  String? given,
  List<String> documented,
  String? fallback,
) {
  if (given == null) {
    return fallback ??
        (throw ArgumentError.value(
          given,
          'contentType',
          '${documented.first} names no media type to send',
        ));
  }
  if (igataEssence(given).contains('*')) {
    throw ArgumentError.value(
      given,
      'contentType',
      'is a range, not a media type',
    );
  }
  if (documented.any((d) => igataMediaMatches(d, given))) return given;
  final last = documented.last;
  final listed = documented.length == 1
      ? last
      : '${documented.sublist(0, documented.length - 1).join(', ')} or $last';
  throw ArgumentError.value(given, 'contentType', 'is not $listed');
}

/// A JSON body: the UTF-8 bytes of [json] encoded.
Uint8List igataJsonBody(Object? json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

/// A text body: the UTF-8 bytes of [text].
Uint8List igataTextBody(String text) => Uint8List.fromList(utf8.encode(text));

/// An `application/x-www-form-urlencoded` body of encoded pairs.
Uint8List igataFormBody(List<(String, String)> pairs) =>
    Uint8List.fromList(utf8.encode(igataQueryString(pairs)));

/// The bytes a request sends, as a binary body or a multipart file part:
/// bytes, or a stream that gives them while the request is sent.
final class IgataBinaryContent {
  /// Content of [bytes]; [filename] and [contentType] are a multipart
  /// part's.
  new(Uint8List this.bytes, {this.filename, this.contentType})
    : stream = null,
      length = bytes.length;

  /// Content [stream] gives, [length] bytes where it is known; [filename]
  /// and [contentType] are a multipart part's. The stream is read once.
  const new stream(
    Stream<List<int>> this.stream, {
    this.length,
    this.filename,
    this.contentType,
  }) : bytes = null;

  /// The bytes, where it is not a stream.
  final Uint8List? bytes;

  /// The stream, where it is one.
  final Stream<List<int>>? stream;

  /// The number of bytes, where it is known.
  final int? length;

  /// The file name of a multipart file part (`blob` where it is `null`).
  final String? filename;

  /// The media type of a multipart file part.
  final String? contentType;

  /// Equal where the bytes are (by content), or the stream is the same, and
  /// the rest are.
  @override
  bool operator ==(Object other) {
    if (other is! IgataBinaryContent ||
        !identical(other.stream, stream) ||
        other.length != length ||
        other.filename != filename ||
        other.contentType != contentType) {
      return false;
    }
    final mine = bytes;
    // Of the same stream.
    if (mine == null) return true;
    final theirs = other.bytes!;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(length, filename, contentType, stream);

  @override
  String toString() {
    final name = filename == null ? '' : ', $filename';
    final type = contentType == null ? '' : ', $contentType';
    return 'IgataBinaryContent(${length ?? '?'} bytes$name$type)';
  }
}

/// The body [content] sends: its bytes, or its stream, whose length, where
/// it is known, goes in [headers] as `content-length`.
(Uint8List?, Stream<List<int>>?) igataBinaryBody(
  IgataBinaryContent content,
  Map<String, String> headers,
) {
  final stream = content.stream;
  if (stream == null) return (content.bytes, null);
  if (content.length case final length?) {
    headers['content-length'] = '$length';
  }
  return (null, stream);
}

/// A part of a multipart body.
final class IgataMultipartPart {
  /// A text part.
  const new text(
    this.name,
    String this.text, {
    this.contentType,
    this.headers = const [],
  }) : content = null,
       filename = null;

  /// A file part of [content]: its file name, or `blob`, and its media
  /// type, or else [contentType], or else `application/octet-stream`.
  new file(
    this.name,
    IgataBinaryContent this.content, {
    String? contentType,
    this.headers = const [],
  }) : text = null,
       filename = content.filename ?? 'blob',
       contentType =
           content.contentType ?? contentType ?? 'application/octet-stream';

  /// [part] with [headers].
  new _headed(IgataMultipartPart part, this.headers)
    : name = part.name,
      text = part.text,
      content = part.content,
      filename = part.filename,
      contentType = part.contentType;

  /// Its other headers, as written: names and values, after its
  /// `content-type`. A `content-disposition` takes the place of the one
  /// the part has (`attachment`, a file's), and a
  /// `content-transfer-encoding` (`base64`, `quoted-printable`; `7bit`,
  /// `8bit` and `binary` as they are) encodes its content.
  final List<(String, String)> headers;

  /// The field name; `null` for a part by position without one (an item of
  /// a multipart body that is an array, OpenAPI 3.2, but
  /// `multipart/form-data`'s), which has no `content-disposition` but a
  /// file part's `attachment` one, for its file name.
  final String? name;

  /// The text of a text part.
  final String? text;

  /// The content of a file part.
  final IgataBinaryContent? content;

  /// The file name of a file part.
  final String? filename;

  /// The part's media type, if any.
  final String? contentType;
}

/// The parts of a multipart field from a JSON-like value: a list repeats
/// the field, binary content is a file, an object is JSON, `null` is left
/// out. [contentType] is the media type of each part, where the field's
/// encoding names one.
void igataMultipartField(
  List<IgataMultipartPart> parts,
  String name,
  Object? value, {
  String? contentType,
}) {
  void one(Object? v) {
    switch (v) {
      case null:
        return;
      case IgataBinaryContent():
        parts.add(IgataMultipartPart.file(name, v, contentType: contentType));
      case String():
        parts.add(IgataMultipartPart.text(name, v, contentType: contentType));
      case num() || bool():
        parts.add(
          IgataMultipartPart.text(name, '$v', contentType: contentType),
        );
      default:
        parts.add(
          IgataMultipartPart.text(
            name,
            jsonEncode(v),
            contentType: contentType ?? 'application/json',
          ),
        );
    }
  }

  if (value is List<Object?>) {
    for (final item in value) {
      one(item);
    }
  } else {
    one(value);
  }
}

/// The parts of a `multipart/form-data` field whose encoding states its
/// style (OpenAPI 3.1, 3.2): its pairs as [igataQueryParameter] makes them
/// in [style], each a text part, not percent-encoded. Binary content is a
/// file whatever the style, as [igataMultipartField] makes it.
void igataMultipartStyled(
  List<IgataMultipartPart> parts,
  String name,
  Object? value, {
  String style = 'form',
  bool explode = true,
}) {
  if (value is IgataBinaryContent ||
      (value is List<Object?> && value.any((v) => v is IgataBinaryContent))) {
    igataMultipartField(parts, name, value);
    return;
  }
  final pairs = <(String, String)>[];
  igataQueryParameter(pairs, name, value, style: style, explode: explode);
  for (final (k, v) in pairs) {
    parts.add(
      IgataMultipartPart.text(Uri.decodeComponent(k), Uri.decodeComponent(v)),
    );
  }
}

/// The parts of a multipart body that is an array (OpenAPI 3.2) from its
/// JSON-like [items], one by position each: binary content a file, a
/// string, number or boolean a text part, any other value (`null` too) its
/// JSON text with `content-type: application/json`. Each part has the
/// media type of its position in [prefix], or past them [rest], where it
/// names one, and the name of its position in [names], or past them
/// [restName], where it is given (a `multipart/form-data` body's, which
/// its Encoding Objects' `Content-Disposition` headers state).
List<IgataMultipartPart> igataMultipartItems(
  List<Object?> items, {
  List<String?> prefix = const [],
  String? rest,
  List<String?> names = const [],
  String? restName,
}) => [
  for (final (i, item) in items.indexed)
    if ((
          i < prefix.length ? prefix[i] : rest,
          i < names.length ? names[i] : restName,
        )
        case (final type, final name))
      switch (item) {
        IgataBinaryContent() => IgataMultipartPart.file(
          name,
          item,
          contentType: type,
        ),
        String() => IgataMultipartPart.text(name, item, contentType: type),
        num() ||
        bool() => IgataMultipartPart.text(name, '$item', contentType: type),
        _ => IgataMultipartPart.text(
          name,
          jsonEncode(item),
          contentType: type ?? 'application/json',
        ),
      },
];

/// A header an Encoding Object states for parts of a multipart body: its
/// [name], its [text] for each part it applies to, by the part's index among
/// them (`null` for none), and whether a part must have it ([required]).
final class const IgataPartHeader(
  /// Its name.
  final String name,

  /// Its text for the part of an index.
  final String? Function(int index) text, {

  /// Whether each part it applies to must have it.
  final bool required = false,
});

/// [parts] with the headers the Encoding Objects state for them: [named]
/// those of each name, each part's by its index among those of its name;
/// else [prefix] those of each position, and [rest] those past them, each
/// part's by its index among those. Throws [ArgumentError] where a part has
/// no text of a header it must have.
List<IgataMultipartPart> igataPartHeaders(
  List<IgataMultipartPart> parts, {
  Map<String, List<IgataPartHeader>> named = const {},
  List<List<IgataPartHeader>> prefix = const [],
  List<IgataPartHeader> rest = const [],
}) {
  final counts = <String, int>{};
  return [
    for (final (i, part) in parts.indexed)
      if (named.isNotEmpty
              ? (
                  named[part.name] ?? const <IgataPartHeader>[],
                  counts.update(
                    part.name ?? '',
                    (n) => n + 1,
                    ifAbsent: () => 0,
                  ),
                )
              : i < prefix.length
              ? (prefix[i], 0)
              : (rest, i - prefix.length)
          case (final headers, final index))
        headers.isEmpty
            ? part
            : IgataMultipartPart._headed(part, [
                ...part.headers,
                ..._partHeaderTexts(headers, index),
              ]),
  ];
}

/// The names and texts of [headers] for the part of [index] among those
/// they apply to. Throws [ArgumentError] where it has no text of one it must
/// have.
List<(String, String)> _partHeaderTexts(
  List<IgataPartHeader> headers,
  int index,
) => [
  for (final h in headers)
    if (h.text(index) case final text?)
      (h.name, text)
    else if (h.required)
      throw ArgumentError.notNull(h.name),
];

/// A multipart body and its content-type (with the boundary) for
/// [mediaType] (`multipart/form-data`, `multipart/mixed`, …): bytes, or,
/// where a part is a stream, a stream, whose length is known where every
/// part's is.
(IgataBinaryContent, String) igataMultipartBody(
  String mediaType,
  List<IgataMultipartPart> parts, {
  String? boundary,
}) {
  final b = boundary ?? _boundary();
  final segments = <IgataBinaryContent>[];
  final out = BytesBuilder(copy: false);
  for (final part in parts) {
    _writePart(out, segments, b, part);
  }
  out.add(utf8.encode('--$b--\r\n'));
  final type = '$mediaType; boundary=$b';
  final last = IgataBinaryContent(out.takeBytes());
  if (segments.isEmpty) return (last, type);
  segments.add(last);
  final known = segments.every((s) => s.length != null);
  return (
    IgataBinaryContent.stream(
      _concat(segments),
      length: known ? segments.fold<int>(0, (n, s) => n + s.length!) : null,
    ),
    type,
  );
}

/// A multipart body of [items] as they come, and its content-type (with the
/// boundary) for [mediaType]: a multipart body with an `itemSchema`
/// (OpenAPI 3.2), each item, a JSON-like value and the headers its Encoding
/// Objects state (see [igataPartHeaders]), one part as
/// [igataMultipartItems] makes it, by its position.
(IgataBinaryContent, String) igataMultipartStream(
  String mediaType,
  Stream<(Object?, List<IgataPartHeader>)> items, {
  List<String?> prefix = const [],
  String? rest,
  List<String?> names = const [],
  String? restName,
  String? boundary,
}) {
  final b = boundary ?? _boundary();
  var i = 0;
  // The segments of the next item's part.
  List<IgataBinaryContent> next(Object? item, List<IgataPartHeader> headers) {
    final segments = <IgataBinaryContent>[];
    final out = BytesBuilder(copy: false);
    final part = igataPartHeaders(
      igataMultipartItems(
        [item],
        prefix: [i < prefix.length ? prefix[i] : rest],
        names: [i < names.length ? names[i] : restName],
      ),
      rest: headers,
    ).single;
    i++;
    _writePart(out, segments, b, part);
    return segments..add(IgataBinaryContent(out.takeBytes()));
  }

  final parts = _reading<_Item, List<IgataBinaryContent>>(
    items,
    (item, out) => out.add(next(item.$1, item.$2)),
    done: (out) => out.add([IgataBinaryContent(utf8.encode('--$b--\r\n'))]),
  );
  return (
    IgataBinaryContent.stream(parts.asyncExpand(_concat)),
    '$mediaType; boundary=$b',
  );
}

/// An item of a multipart body sent as a stream, and its part's headers.
typedef _Item = (Object?, List<IgataPartHeader>);

/// Writes [part] of a multipart body of the boundary [b] to [out]: its
/// delimiter, headers and content, where it is bytes; where it is a stream,
/// [out]'s bytes so far, then the stream, are added to [segments].
void _writePart(
  BytesBuilder out,
  List<IgataBinaryContent> segments,
  String b,
  IgataMultipartPart part,
) {
  void line(String text) => out.add(utf8.encode('$text\r\n'));
  void header(String name, String value) {
    if (_lineBreaks.hasMatch(value)) {
      throw ArgumentError.value(value, name, 'a line break in a header');
    }
    line('$name: $value');
  }

  line('--$b');
  final name = part.name;
  final content = part.content;
  // Its own headers: a content-disposition in place of the part's, a
  // content-transfer-encoding its content's.
  var disposition = true;
  var transfer = 'binary';
  for (final (header, value) in part.headers) {
    switch (header.toLowerCase()) {
      case 'content-disposition':
        disposition = false;
      case 'content-transfer-encoding':
        transfer = value.trim().toLowerCase();
        if (!_transferEncodings.contains(transfer)) {
          throw ArgumentError.value(
            value,
            header,
            'not a content-transfer-encoding this client writes',
          );
        }
    }
  }
  void headers() {
    if (part.contentType case final type?) header('content-type', type);
    for (final (name, value) in part.headers) {
      header(name, value);
    }
    line('');
  }

  if (content != null) {
    final filename = 'filename="${_quote(part.filename!)}"';
    if (disposition) {
      line(
        name == null
            ? 'content-disposition: attachment; $filename'
            : 'content-disposition: form-data; name="${_quote(name)}"; '
                  '$filename',
      );
    }
    headers();
    if (content.bytes case final bytes?) {
      out.add(_TransferEncoder(transfer).all(bytes));
    } else {
      segments
        ..add(IgataBinaryContent(out.takeBytes()))
        ..add(
          transfer == 'binary'
              ? content
              : IgataBinaryContent.stream(
                  _TransferEncoder(transfer).bind(content.stream!),
                ),
        );
    }
    line('');
  } else {
    if (name != null && disposition) {
      line('content-disposition: form-data; name="${_quote(name)}"');
    }
    headers();
    out.add(_TransferEncoder(transfer).all(utf8.encode(part.text!)));
    line('');
  }
}

/// A CR or LF, which a header's value may not hold.
final RegExp _lineBreaks = RegExp('[\r\n]');

/// The content-transfer-encodings a part is written in (RFC 2045).
const Set<String> _transferEncodings = {
  'base64',
  'quoted-printable',
  '7bit',
  '8bit',
  'binary',
};

/// Bytes encoded in a content-transfer-encoding (RFC 2045), chunk by chunk:
/// `base64` in lines of 76 characters, `quoted-printable` (every byte but
/// the printable ones but `=` as `=XX`, in lines of 76 characters with
/// soft line breaks), others as they are.
final class _TransferEncoder(final String encoding) {
  /// The bytes of a base64 line not yet whole.
  final List<int> _pending = [];

  /// The characters of the quoted-printable line written so far.
  int _column = 0;

  /// Whether a line has been written: the next one follows a line break.
  bool _lines = false;

  /// [bytes] encoded whole.
  List<int> all(List<int> bytes) => [...add(bytes), ...close()];

  /// [stream]'s bytes encoded as they come.
  Stream<List<int>> bind(Stream<List<int>> stream) => _reading(
    stream,
    (chunk, out) => out.add(add(chunk)),
    done: (out) => out.add(close()),
  );

  /// The encoding of [bytes], after those before them.
  List<int> add(List<int> bytes) {
    switch (encoding) {
      case 'base64':
        _pending.addAll(bytes);
        final out = <int>[];
        // 57 bytes are a line of 76 characters.
        var at = 0;
        for (; at + 57 <= _pending.length; at += 57) {
          out.addAll(_base64Line(_pending.sublist(at, at + 57)));
        }
        _pending.removeRange(0, at);
        return out;
      case 'quoted-printable':
        final out = <int>[];
        for (final byte in bytes) {
          final text = byte >= 33 && byte <= 126 && byte != 0x3D
              ? String.fromCharCode(byte)
              : '=${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}';
          if (_column + text.length > 75) {
            out.addAll(const [0x3D, 0x0D, 0x0A]);
            _column = 0;
          }
          out.addAll(latin1.encode(text));
          _column += text.length;
        }
        return out;
      default:
        return bytes;
    }
  }

  /// What is left: the last base64 line.
  List<int> close() => encoding == 'base64' && _pending.isNotEmpty
      ? _base64Line(_pending)
      : const [];

  List<int> _base64Line(List<int> bytes) {
    final line = latin1.encode(base64.encode(bytes));
    final out = [
      if (_lines) ...const [0x0D, 0x0A],
      ...line,
    ];
    _lines = true;
    return out;
  }
}

Stream<List<int>> _concat(List<IgataBinaryContent> segments) async* {
  for (final segment in segments) {
    if (segment.stream case final stream?) {
      yield* stream;
    } else {
      yield segment.bytes!;
    }
  }
}

String _quote(String text) =>
    text.replaceAll('\r', '%0D').replaceAll('\n', '%0A').replaceAll('"', '%22');

final Random _random = Random();

String _boundary() {
  const chars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  return 'igata-${[for (var i = 0; i < 24; i++) chars[_random.nextInt(chars.length)]].join()}';
}

/// The body of [response] as JSON; `null` when it is empty.
/// Throws [IgataResponseBodyException] when it is not JSON.
Object? igataReadJson(IgataRawResponse response) {
  if (response.body.isEmpty) return null;
  final String text;
  try {
    text = utf8.decode(response.body);
  } on FormatException catch (e) {
    throw IgataResponseBodyException(response, 'body is not UTF-8', e);
  }
  try {
    return jsonDecode(text);
  } on FormatException catch (e) {
    throw IgataResponseBodyException(response, 'body is not valid JSON', e);
  }
}

/// The body of [response] as text (UTF-8, malformed bytes replaced).
String igataReadText(IgataRawResponse response) =>
    utf8.decode(response.body, allowMalformed: true);

/// Decodes a body with [decode], turning its [FormatException] into a
/// [IgataResponseBodyException] for [response].
T igataDecodeBody<T>(IgataRawResponse response, T Function() decode) {
  try {
    return decode();
  } on FormatException catch (e) {
    throw IgataResponseBodyException(response, e.message, e);
  }
}

// A multipart response's parts, and a form response's fields, are read by
// the shape of the value they make, which the generated code gives: a
// String, how one value is read (`text`, `json`, `bytes`, `any`; see
// [_Reader.value]); an object, `(fields: {name: shape}, other: shape)`, the
// shapes of its fields and of other keys; an array, `(prefix: [shape],
// rest: shape)`, the shapes of its items by position and past them; or a
// function that returns a shape, for a type that reaches itself.

/// The fields of [response]'s body, a multipart body, as a JSON-like
/// object: each part by the `name` of its `content-disposition`, read as
/// the shape of its field in [fields], or [other], says; several parts of a
/// name, or those of an array, a list. A field [styles] names (`(style,
/// explode)`, OpenAPI 3.2) is read from the parts its style writes (see
/// [igataMultipartStyled]). `null` where the body is empty. Throws
/// [IgataResponseBodyException] where the body is not multipart, a part has no
/// name, or a value is not what it is read as.
Map<String, Object?>? igataPartFields(
  IgataRawResponse response, {
  Map<String, Object?> fields = const {},
  Object? other = 'any',
  Map<String, (String, bool)> styles = const {},
}) {
  final parts = _parts(response);
  if (parts == null) return null;
  return _Reader(response, form: false).fields(
    [
      for (final part in parts)
        (
          name:
              part.name ??
              (throw IgataResponseBodyException(
                response,
                'a part without a name',
              )),
          part: part,
          raw: null,
        ),
    ],
    (fields: fields, other: other),
    styles,
  );
}

/// The items of [response]'s body, a multipart body that is an array
/// (OpenAPI 3.2), as a JSON-like list: its parts by position, each read as
/// the shape of its position in [prefix], or past them [rest], says.
/// `null` where the body is empty. Throws [IgataResponseBodyException] where the
/// body is not multipart, or a value is not what it is read as.
List<Object?>? igataPartItems(
  IgataRawResponse response, {
  List<Object?> prefix = const [],
  Object? rest = 'any',
}) {
  final parts = _parts(response);
  if (parts == null) return null;
  final reader = _Reader(response, form: false);
  return [
    for (final (i, part) in parts.indexed)
      reader.entry(
        (name: '', part: part, raw: null),
        i < prefix.length ? prefix[i] : rest,
        '\$[$i]',
      ),
  ];
}

/// The fields of [response]'s body, an `application/x-www-form-urlencoded`
/// body, as a JSON-like object: its pairs (`+` a space, percent-encoded
/// UTF-8) read as the shape of their field in [fields], or [other], says;
/// several pairs of a name, or those of an array, a list. A field [styles]
/// names (`(style, explode)`) is read from the pairs its style writes (see
/// [igataQueryParameter]). Throws [IgataResponseBodyException] where a pair is
/// not percent-encoded, or a value is not what it is read as.
Map<String, Object?> igataFormFields(
  IgataRawResponse response, {
  Map<String, Object?> fields = const {},
  Object? other = 'any',
  Map<String, (String, bool)> styles = const {},
}) {
  final reader = _Reader(response, form: true);
  final text = utf8.decode(response.body, allowMalformed: true);
  return reader.fields(
    [
      for (final pair in text.split('&'))
        if (pair.isNotEmpty)
          switch (pair.indexOf('=')) {
            -1 => (name: reader.decode(pair), part: null, raw: ''),
            final i => (
              name: reader.decode(pair.substring(0, i)),
              part: null,
              raw: pair.substring(i + 1),
            ),
          },
    ],
    (fields: fields, other: other),
    styles,
  );
}

/// A part of a multipart response: its name, media type, headers (by
/// lower-case name) and bytes (as its `content-transfer-encoding` decodes
/// them).
typedef _Part = ({
  String? name,
  String? contentType,
  Map<String, String> headers,
  Uint8List body,
});

/// A named value of a body: a multipart `part`, or a form's `raw` value,
/// still percent-encoded.
typedef _Entry = ({String name, _Part? part, String? raw});

/// The JSON-like values of a multipart or [form] response's entries, read
/// by their shapes.
final class _Reader(
  final IgataRawResponse response, {
  required final bool form,
}) {
  /// [raw], a form's text, percent-decoded (`+` a space; UTF-8, malformed
  /// bytes replaced); a multipart part's text as it is.
  String decode(String raw) {
    if (!form) return raw;
    if (_malformedPercent.hasMatch(raw)) {
      throw IgataResponseBodyException(
        response,
        'a form body with a malformed percent-encoding',
      );
    }
    return utf8.decode([
      for (final m in _formToken.allMatches(raw))
        ...switch (m[1]) {
          final hex? => [int.parse(hex, radix: 16)],
          _ when m[0] == '+' => const [0x20],
          _ => utf8.encode(m[0]!),
        },
    ], allowMalformed: true);
  }

  /// The object of [entries], of the object [shape], each field in its
  /// style in [styles], or else unstyled.
  Map<String, Object?> fields(
    List<_Entry> entries,
    ({Map<String, Object?> fields, Object? other}) shape,
    Map<String, (String, bool)> styles,
  ) {
    final byName = <String, List<_Entry>>{};
    for (final e in entries) {
      (byName[e.name] ??= []).add(e);
    }
    final claimed = <String>{};
    final out = <String, Object?>{};
    for (final MapEntry(key: name, value: field) in shape.fields.entries) {
      final style = styles[name];
      final value = style == null
          ? _unstyled(byName, claimed, name, field)
          : _styled(byName, claimed, name, field, style, shape.fields.keys);
      if (value != _absent) out[name] = value;
    }
    for (final MapEntry(key: name, value: es) in byName.entries) {
      if (claimed.contains(name)) continue;
      out[name] = many(es, shape.other, '\$.$name');
    }
    return out;
  }

  /// The value of the field [name] where it is unstyled: its entries.
  Object? _unstyled(
    Map<String, List<_Entry>> byName,
    Set<String> claimed,
    String name,
    Object? shape,
  ) {
    final es = byName[name];
    if (es == null) return _absent;
    claimed.add(name);
    return many(es, shape, '\$.$name');
  }

  /// The value of the field [name] in [style]: an array's items, each an
  /// entry where exploded, else split from its one entry; an object's
  /// fields, `name[key]` entries (`deepObject`), each an entry of its own
  /// name where exploded (the object's own fields, but those of [own], the
  /// body's), else pairs split from its one entry; any other value its
  /// entry. Bytes are their entries whatever the style.
  Object? _styled(
    Map<String, List<_Entry>> byName,
    Set<String> claimed,
    String name,
    Object? shape,
    (String, bool) style,
    Iterable<String> own,
  ) {
    final (kind, explode) = style;
    final path = '\$.$name';
    final s = _resolve(shape);
    switch (s) {
      case (fields: Map<String, Object?>(), other: _) when kind == 'deepObject':
        final tree = <String, Object>{};
        for (final MapEntry(key: n, value: es) in byName.entries) {
          // `name[a][b]`, whose keys are a and b.
          if (!n.startsWith(name) ||
              !_deepKeys.hasMatch(n.substring(name.length))) {
            continue;
          }
          claimed.add(n);
          final keys = [
            for (final m in _deepKey.allMatches(n.substring(name.length)))
              m[1]!,
          ];
          var node = tree;
          for (final key in keys.sublist(0, keys.length - 1)) {
            node = switch (node[key] ??= <String, Object>{}) {
              final Map<String, Object> inner => inner,
              _ => throw IgataResponseBodyException(
                response,
                '$path: $key has both a value and keys',
              ),
            };
          }
          if (node.containsKey(keys.last)) {
            throw IgataResponseBodyException(
              response,
              '$path: ${keys.last} has both a value and keys',
            );
          }
          node[keys.last] = es;
        }
        if (tree.isEmpty) return _absent;
        return _deep(tree, s, path);
      // Keys it does not name cannot be told from the body's.
      case (fields: final Map<String, Object?> fields, other: _) when explode:
        final keys = [
          for (final key in fields.keys)
            if (!own.contains(key) &&
                !claimed.contains(key) &&
                byName.containsKey(key))
              key,
        ];
        if (keys.isEmpty) return _absent;
        claimed.addAll(keys);
        return {
          for (final key in keys)
            key: many(byName[key]!, fields[key], '$path.$key'),
        };
      case (fields: final Map<String, Object?> fields, other: final other):
        final es = byName[name];
        if (es == null) return _absent;
        claimed.add(name);
        final pieces = [for (final e in es) ..._split(e, kind)];
        return {
          for (var i = 0; i + 1 < pieces.length; i += 2)
            decode(pieces[i]): value(
              decode(pieces[i + 1]),
              fields[decode(pieces[i])] ?? other,
              '$path.${decode(pieces[i])}',
            ),
        };
      case (prefix: final List<Object?> prefix, rest: final rest)
          when !explode && _kind(rest) != 'bytes':
        final es = byName[name];
        if (es == null) return _absent;
        claimed.add(name);
        final pieces = [for (final e in es) ..._split(e, kind)];
        return [
          for (final (i, piece) in pieces.indexed)
            value(
              decode(piece),
              i < prefix.length ? prefix[i] : rest,
              '$path[$i]',
            ),
        ];
      default:
        return _unstyled(byName, claimed, name, s);
    }
  }

  /// The object of a `deepObject` field's entries, by their keys: a key
  /// with keys of its own an object, else its entries.
  Map<String, Object?> _deep(
    Map<String, Object> tree,
    Object? shape,
    String path,
  ) => {
    for (final MapEntry(:key, value: node) in tree.entries)
      key: node is Map<String, Object>
          ? _deep(node, _fieldShape(shape, key), '$path.$key')
          : many(node as List<_Entry>, _fieldShape(shape, key), '$path.$key'),
  };

  /// The pieces of [e]'s text between the delimiters of [style]: `,`
  /// (`form`), a space (`spaceDelimited`), `|` (`pipeDelimited`); in a
  /// form, as they are written (`%20` or `+`, `%7C`), before it is decoded.
  List<String> _split(_Entry e, String style) {
    final text = e.raw ?? _partText(response, e.part!, '\$.${e.name}');
    return text.split(switch ((style, form)) {
      ('spaceDelimited', true) => _formSpace,
      ('spaceDelimited', false) => ' ',
      ('pipeDelimited', true) => _formPipe,
      ('pipeDelimited', false) => '|',
      _ => ',',
    });
  }

  /// The value of [es], the entries of a field of [shape]: an array's items,
  /// or, where there are several, a list of them, else the one.
  Object? many(List<_Entry> es, Object? shape, String path) {
    final s = _resolve(shape);
    if (s case (prefix: final List<Object?> prefix, rest: final rest)) {
      return [
        for (final (i, e) in es.indexed)
          entry(e, i < prefix.length ? prefix[i] : rest, '$path[$i]'),
      ];
    }
    if (es.length == 1) return entry(es.single, s, path);
    return [for (final (i, e) in es.indexed) entry(e, s, '$path[$i]')];
  }

  /// The value of [e], read as [shape] says: a part as [_partValue] reads
  /// it, a form's value decoded as [value] reads it.
  Object? entry(_Entry e, Object? shape, String path) => switch (e.part) {
    final part? => _partValue(response, part, _kind(shape), path),
    null => value(decode(e.raw!), shape, path),
  };

  /// [text] read as [shape] says: as JSON where it is `json`, an object or
  /// an array; else as it is.
  Object? value(String text, Object? shape, String path) =>
      _kind(shape) == 'json' ? _json(response, text, path) : text;
}

/// A field [_Reader.fields] does not find.
const Object _absent = Object();

/// The shape of the field [key] of a value of [shape]: an object's field's
/// or other keys'; `any` where it is not an object.
Object? _fieldShape(Object? shape, String key) => switch (_resolve(shape)) {
  (fields: final Map<String, Object?> fields, other: final other) =>
    fields[key] ?? other,
  _ => 'any',
};

/// [shape], or what it returns where it is a function.
Object? _resolve(Object? shape) =>
    shape is Object? Function() ? shape() : shape;

/// How a value of [shape] is read whole: as it says where it is a String,
/// else (an object, an array) as JSON.
String _kind(Object? shape) => switch (_resolve(shape)) {
  final String kind => kind,
  _ => 'json',
};

/// A `%` not followed by two hex digits.
final RegExp _malformedPercent = RegExp('%(?![0-9A-Fa-f]{2})');

/// A percent-encoded byte, a `+`, or other characters.
final RegExp _formToken = RegExp('%([0-9A-Fa-f]{2})|\\+|[^%+]+');

/// A `deepObject` key: `[key]`.
final RegExp _deepKey = RegExp(r'\[([^\]]*)\]');

/// One or more `deepObject` keys: `[a][b]`.
final RegExp _deepKeys = RegExp(r'^(?:\[[^\]]*\])+$');

/// A space and `|` between items in a form, as written.
final RegExp _formSpace = RegExp(r'%20|\+');
final RegExp _formPipe = RegExp('%7C', caseSensitive: false);

/// [text] as JSON. Throws [IgataResponseBodyException] where it is not.
Object? _json(IgataRawResponse response, String text, String path) {
  try {
    return jsonDecode(text);
  } on FormatException catch (e) {
    throw IgataResponseBodyException(response, '$path: not valid JSON', e);
  }
}

/// The text of [part], in the `charset` of its `content-type` (UTF-8 where
/// it names none, malformed bytes replaced). Throws [IgataResponseBodyException]
/// where it names a charset Dart does not know or the bytes are not in it.
String _partText(IgataRawResponse response, _Part part, String path) {
  final charset = _parameter(part.contentType ?? '', 'charset');
  final encoding = charset == null ? utf8 : Encoding.getByName(charset);
  if (encoding == null) {
    throw IgataResponseBodyException(
      response,
      '$path: an unknown charset, $charset',
    );
  }
  if (encoding is Utf8Codec) {
    return utf8.decode(part.body, allowMalformed: true);
  }
  try {
    return encoding.decode(part.body);
  } on FormatException catch (e) {
    throw IgataResponseBodyException(response, '$path: not $charset', e);
  }
}

/// The value of [part] read as [kind] says: `bytes` its bytes; `text` its
/// text ([_partText]); `json` its text as JSON; `any` its text as JSON
/// where its media type is JSON, its text where it is text or it has none,
/// and else its bytes. [path] is the part's, for messages.
Object? _partValue(
  IgataRawResponse response,
  _Part part,
  String kind,
  String path,
) {
  final type = part.contentType;
  final essence = type == null ? null : igataEssence(type);
  final read = switch (kind) {
    'any' => switch (essence) {
      null => 'text',
      'application/json' => 'json',
      _ when essence.endsWith('+json') => 'json',
      'application/xml' => 'text',
      _ when essence.endsWith('+xml') || essence.startsWith('text/') => 'text',
      _ => 'bytes',
    },
    _ => kind,
  };
  if (read == 'bytes') return part.body;
  final text = _partText(response, part, path);
  if (read == 'text') return text;
  return _json(response, text, path);
}

/// The parts of [response]'s body, a multipart body, split at the boundary
/// its `content-type` names; `null` where the body is empty. Throws
/// [IgataResponseBodyException] where it is not a multipart body.
List<_Part>? _parts(IgataRawResponse response) {
  final body = response.body;
  if (body.isEmpty) return null;
  final delimiter = _delimiter(response);
  // Each byte one character, so that indexes in it are the body's.
  final text = latin1.decode(body);
  final parts = <_Part>[];
  var start = _firstDelimiter(text, delimiter);
  while (start != null) {
    final found = _partAt(response, text, start, delimiter);
    if (found == null) break;
    final (:part, :next) = found;
    if (part == null) return parts;
    parts.add(part);
    start = next;
  }
  throw IgataResponseBodyException(
    response,
    'a multipart body without its closing delimiter',
  );
}

/// The parts of [response]'s body, a multipart body, as they arrive, each
/// read as [item], its shape, says (see [igataPartFields]), at `$[i]`: a
/// multipart body with an `itemSchema` (OpenAPI 3.2). An empty body has
/// none. A body without a boundary or its closing delimiter, or a part not
/// what it is read as, ends the stream with an [IgataResponseBodyException].
Stream<Object?> igataPartStream(
  IgataRawResponse response, {
  Object? item = 'any',
}) => igataParts(response, item: item).map((part) => part.value);

/// As [igataPartStream], each part's value with its headers, by lower-case
/// name.
Stream<({Object? value, Map<String, String> headers})> igataParts(
  IgataRawResponse response, {
  Object? item = 'any',
}) {
  late final delimiter = _delimiter(response);
  final reader = _Reader(response, form: false);
  // The bytes not read yet, each one character.
  final unread = StringBuffer();
  // The last of them (a line break before the first), as long as a
  // delimiter with all but the last of the two characters that say whether
  // it is the closing one.
  var tail = '\r\n';
  var i = 0;
  return _reading(
    _bodyBytes(response),
    (chunk, out) {
      // An empty body has no parts, with a boundary or without.
      if (chunk.isEmpty) return;
      final arrived = latin1.decode(chunk);
      unread.write(arrived);
      // Without a delimiter here the part goes on. It is not read again, so
      // that a long one takes the time of its length.
      final seam = '$tail$arrived';
      tail = seam.substring(max(0, seam.length - delimiter.length - 3));
      if (!seam.contains('\r\n$delimiter')) return;
      final text = '$unread';
      var start = _firstDelimiter(text, delimiter)!;
      while (true) {
        final found = _partAt(response, text, start, delimiter);
        if (found == null) break;
        final (:part, :next) = found;
        if (part == null) return out.close();
        out.add((
          value: reader.entry(
            (name: part.name ?? '', part: part, raw: null),
            item,
            '\$[${i++}]',
          ),
          headers: part.headers,
        ));
        start = next;
      }
      unread
        ..clear()
        ..write(text.substring(start));
    },
    done: (_) {
      if (unread.isEmpty) return;
      throw IgataResponseBodyException(
        response,
        'a multipart body without its closing delimiter',
      );
    },
  );
}

/// The delimiter of [response]'s multipart body: `--` and the boundary its
/// `content-type` names. Throws [IgataResponseBodyException] where it names none.
String _delimiter(IgataRawResponse response) {
  final boundary = _parameter(response.contentType ?? '', 'boundary');
  if (boundary == null) {
    throw IgataResponseBodyException(
      response,
      'a multipart body without a boundary',
    );
  }
  return '--$boundary';
}

/// Where the first [delimiter] of [text] starts: at its start, or past a
/// preamble; `null` where it has none.
int? _firstDelimiter(String text, String delimiter) =>
    text.startsWith(delimiter)
    ? 0
    : switch (text.indexOf('\r\n$delimiter')) {
        -1 => null,
        final i => i + 2,
      };

/// The part of [text], a multipart body each of whose bytes is a
/// character, whose [delimiter] starts at [start], and where the next
/// starts; no part where the delimiter is the closing one; `null` where
/// [text] does not hold it whole.
({_Part? part, int next})? _partAt(
  IgataRawResponse response,
  String text,
  int start,
  String delimiter,
) {
  final after = start + delimiter.length;
  if (text.length < after + 2) return null;
  if (text.startsWith('--', after)) return (part: null, next: after + 2);
  // The delimiter's line, the header lines up to an empty one (none where
  // the part has none), the body up to the next delimiter.
  final line = text.indexOf('\r\n', after);
  final split = line < 0 ? -1 : text.indexOf('\r\n\r\n', line);
  final end = split < 0 ? -1 : text.indexOf('\r\n$delimiter', split + 4);
  if (end < 0) return null;
  String? name;
  String? contentType;
  var transfer = 'binary';
  final headers = <String, String>{};
  for (final header in _headerLine.allMatches(text.substring(line, split))) {
    final key = header[1]!.trim().toLowerCase();
    final value = utf8.decode(
      latin1.encode(header[2]!.trim()),
      allowMalformed: true,
    );
    headers[key] = value;
    switch (key) {
      case 'content-type':
        contentType = value;
      case 'content-disposition':
        // As a browser writes `"`, CR and LF in a name.
        name = _parameter(value, 'name')
            ?.replaceAll('%0D', '\r')
            .replaceAll('%0A', '\n')
            .replaceAll('%22', '"');
      case 'content-transfer-encoding':
        transfer = value.toLowerCase();
    }
  }
  return (
    part: (
      name: name,
      contentType: contentType,
      headers: headers,
      body: _transferDecode(
        response,
        latin1.encode(text.substring(split + 4, end)),
        transfer,
      ),
    ),
    next: end + 2,
  );
}

/// A header's line: its name and value.
final RegExp _headerLine = RegExp(r'^([^:\r\n]*):(.*)$', multiLine: true);

/// [bytes], a part's body, decoded from its `content-transfer-encoding`
/// [encoding] (RFC 2045): `base64`, `quoted-printable`, or as they are
/// (`7bit`, `8bit`, `binary`). Throws [IgataResponseBodyException] for another
/// encoding, or bytes not in theirs.
Uint8List _transferDecode(
  IgataRawResponse response,
  Uint8List bytes,
  String encoding,
) {
  final text = latin1.decode(bytes);
  switch (encoding) {
    case '7bit' || '8bit' || 'binary':
      return bytes;
    case 'base64':
      try {
        return base64.decode(text.replaceAll(_space, ''));
      } on FormatException catch (e) {
        throw IgataResponseBodyException(response, 'a part not in base64', e);
      }
    case 'quoted-printable':
      // Soft line breaks out; then `=XX` is a byte.
      final unbroken = text.replaceAll(_softBreak, '');
      if (_malformedQuoted.hasMatch(unbroken)) {
        throw IgataResponseBodyException(
          response,
          'a part not in quoted-printable',
        );
      }
      return Uint8List.fromList([
        for (final m in _quotedToken.allMatches(unbroken))
          ...switch (m[1]) {
            final hex? => [int.parse(hex, radix: 16)],
            _ => latin1.encode(m[0]!),
          },
      ]);
    default:
      throw IgataResponseBodyException(
        response,
        'a part of an unknown content-transfer-encoding, $encoding',
      );
  }
}

/// White space, which base64 text may break lines with.
final RegExp _space = RegExp(r'\s');

/// A quoted-printable soft line break: `=` at a line's end.
final RegExp _softBreak = RegExp(r'=[ \t]*\r\n');

/// A `=` not followed by two hex digits.
final RegExp _malformedQuoted = RegExp('=(?![0-9A-Fa-f]{2})');

/// A quoted-printable byte (`=XX`), or other characters.
final RegExp _quotedToken = RegExp('=([0-9A-Fa-f]{2})|[^=]+');

/// The value of the parameter [name] of a header's [value]
/// (`form-data; name="a"`), a quoted string unquoted (`\"` a `"`); `null`
/// where it has none.
String? _parameter(String value, String name) {
  final match = RegExp(
    '(?:^|;)\\s*$name\\s*=\\s*(?:"((?:[^"\\\\]|\\\\.)*)"|([^;\\s]*))',
    caseSensitive: false,
  ).firstMatch(value);
  if (match == null) return null;
  return match[1]?.replaceAllMapped(_quotedPair, (m) => m[1]!) ?? match[2];
}

/// A quoted string's escaped character: `\"`.
final RegExp _quotedPair = RegExp(r'\\(.)');

// ---------------------------------------------------------------------------
// Streams
// ---------------------------------------------------------------------------

/// An event of a `text/event-stream` body, as the HTML standard reads it.
final class const IgataServerSentEvent(
  /// The values of its `data` lines, joined with line feeds.
  final String data, {

  /// The value of its last `event` line, or `null` for none (the type
  /// `message`).
  final String? event,

  /// The last event ID: the value of the last `id` line, of this event or
  /// one before it; `null` where there is none or it is empty.
  final String? id,

  /// The reconnection time its last `retry` line gives, in milliseconds.
  final int? retry,
}) {
  /// The event as OpenAPI models it: `data`, and `event`, `id` and `retry`
  /// where they are not `null`.
  Map<String, Object?> toJson() => {
    'data': data,
    if (event != null) 'event': event,
    if (id != null) 'id': id,
    if (retry != null) 'retry': retry,
  };

  @override
  bool operator ==(Object other) =>
      other is IgataServerSentEvent &&
      other.data == data &&
      other.event == event &&
      other.id == id &&
      other.retry == retry;

  @override
  int get hashCode => Object.hash(data, event, id, retry);

  @override
  String toString() => 'IgataServerSentEvent(${jsonEncode(toJson())})';
}

/// The bytes of [response]'s body, as they arrive.
Stream<List<int>> _bodyBytes(IgataRawResponse response) =>
    response.bodyStream ?? Stream.value(response.body);

/// What [data] gives of each event of [source], and [done] at its end; an
/// error, of [source] or thrown, ends the stream. Cancelling it cancels
/// [source] at once, where an `await for` would wait for its next event
/// first.
Stream<T> _reading<S, T>(
  Stream<S> source,
  void Function(S event, EventSink<T> out) data, {
  void Function(EventSink<T> out)? done,
}) async* {
  yield* source.transform(
    StreamTransformer.fromHandlers(
      handleData: (event, out) {
        try {
          data(event, out);
        } catch (e, s) {
          out
            ..addError(e, s)
            ..close();
        }
      },
      handleError: (e, s, out) => out
        ..addError(e, s)
        ..close(),
      handleDone: (out) {
        try {
          done?.call(out);
        } catch (e, s) {
          out.addError(e, s);
        }
        out.close();
      },
    ),
  );
}

/// The text of [response]'s body, as it arrives; bytes that are not UTF-8
/// are an [IgataResponseBodyException].
Stream<String> _utf8(IgataRawResponse response) {
  Never fail(Object error) =>
      throw IgataResponseBodyException(response, 'body is not UTF-8', error);
  return utf8.decoder
      .bind(_bodyBytes(response))
      .handleError(fail, test: (e) => e is FormatException);
}

/// The parts of [text] between [separator]s, each once it has ended.
Stream<String> _split(Stream<String> text, String separator) {
  final part = StringBuffer();
  return _reading(text, (chunk, out) {
    var start = 0;
    for (
      var end = chunk.indexOf(separator);
      end >= 0;
      end = chunk.indexOf(separator, start)
    ) {
      part.write(chunk.substring(start, end));
      out.add('$part');
      part.clear();
      start = end + 1;
    }
    part.write(chunk.substring(start));
  }, done: (out) => out.add('$part'));
}

/// The JSON values of [response]'s body, a JSON sequence, as they arrive:
/// one per line (JSON Lines, NDJSON), or, where [records], one after each
/// record separator (JSON text sequences); white space alone is none. A
/// body that is not UTF-8, or a value that is not JSON, ends the stream with
/// an [IgataResponseBodyException].
Stream<Object?> igataJsonItems(
  IgataRawResponse response, {
  bool records = false,
}) {
  var i = 0;
  final texts = _split(_utf8(response), records ? '\u001E' : '\n');
  return _reading(texts, (text, out) {
    if (text.trim().isEmpty) return;
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException catch (e) {
      throw IgataResponseBodyException(response, '\$[$i]: not valid JSON', e);
    }
    i++;
    out.add(json);
  });
}

/// The events of [response]'s body, a `text/event-stream`, as they arrive,
/// read as the HTML standard reads them: UTF-8 (malformed bytes replaced, a
/// leading byte order mark dropped) in lines; an event at each empty line
/// after `data`.
Stream<IgataServerSentEvent> igataEvents(IgataRawResponse response) {
  final data = StringBuffer();
  var event = '';
  var id = '';
  int? retry;
  // The decoder drops a leading byte order mark.
  final lines = const LineSplitter().bind(
    const Utf8Decoder(allowMalformed: true).bind(_bodyBytes(response)),
  );
  return _reading(lines, (line, out) {
    if (line.isEmpty) {
      if (data.isNotEmpty) {
        final text = '$data';
        out.add(
          IgataServerSentEvent(
            text.substring(0, text.length - 1),
            event: event.isEmpty ? null : event,
            id: id.isEmpty ? null : id,
            retry: retry,
          ),
        );
      }
      data.clear();
      event = '';
      retry = null;
      return;
    }
    if (line.startsWith(':')) return;
    final colon = line.indexOf(':');
    final name = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (name) {
      case 'data':
        data
          ..write(value)
          ..write('\n');
      case 'event':
        event = value;
      case 'id':
        if (!value.contains('\u0000')) id = value;
      case 'retry':
        // ASCII digits only; a number too large for an int is none.
        if (_digits.hasMatch(value)) retry = int.tryParse(value) ?? retry;
    }
  });
}

final RegExp _digits = RegExp(r'^[0-9]+$');

/// [items], the JSON values of [response]'s body, decoded with [decode],
/// each at `$[i]`; a [FormatException] of [decode] ends the stream with a
/// [IgataResponseBodyException].
Stream<T> igataItems<T, J>(
  IgataRawResponse response,
  Stream<J> items,
  T Function(J json, String path) decode,
) {
  var i = 0;
  return _reading(items, (item, out) {
    final T value;
    try {
      value = decode(item, '\$[${i++}]');
    } on FormatException catch (e) {
      throw IgataResponseBodyException(response, e.message, e);
    }
    out.add(value);
  });
}

/// Whether [response] is read as a stream: as the first of [media] (each a
/// media type and whether it is read as one) its content-type matches, or
/// else as the first.
bool igataReadsStream(IgataRawResponse response, List<(String, bool)> media) {
  final contentType = response.contentType ?? '';
  for (final (type, stream) in media) {
    if (igataMediaMatches(type, contentType)) return stream;
  }
  return media.first.$2;
}

/// A JSON sequence body of [items], each as the JSON [encode] gives it, and
/// a line feed: a JSON value per line (JSON Lines, NDJSON), or, where
/// [records], after a record separator (JSON text sequences).
Stream<List<int>> igataJsonItemsBody<T>(
  Stream<T> items,
  Object? Function(T item) encode, {
  bool records = false,
}) => items.map(
  (item) =>
      utf8.encode('${records ? '\u001E' : ''}${jsonEncode(encode(item))}\n'),
);

/// A `text/event-stream` body of [events], each as the object [encode]
/// gives it (as [IgataServerSentEvent.toJson] does): its `event`, `id` and
/// `retry` lines where it has them, a `data` line for each line of its
/// `data` (its JSON text where it is not a string), and an empty line. An
/// `event`, `id` or `retry` with a line break, which one line cannot hold,
/// ends the stream with an [ArgumentError].
Stream<List<int>> igataEventsBody<T>(
  Stream<T> events,
  Object? Function(T event) encode,
) => events
    .map((event) => encode(event) as Map<String, Object?>)
    // Ends the stream where it throws.
    .takeWhile((json) {
      for (final field in _eventFields) {
        final value = json[field];
        if (value != null && _lineBreaks.hasMatch('$value')) {
          throw ArgumentError.value(value, field, 'a line break in an event');
        }
      }
      return true;
    })
    .map((json) {
      final out = StringBuffer();
      for (final field in _eventFields) {
        if (json[field] case final value?) out.write('$field: $value\n');
      }
      switch (json['data']) {
        case null:
          break;
        case final String data:
          for (final line in data.split(_lineBreak)) {
            out.write('data: $line\n');
          }
        case final data:
          out.write('data: ${jsonEncode(data)}\n');
      }
      out.write('\n');
      return utf8.encode('$out');
    });

/// The fields of a sent event that are one line each.
const List<String> _eventFields = ['event', 'id', 'retry'];

/// A line break: CRLF, LF or CR.
final RegExp _lineBreak = RegExp('\r\n|\r|\n');

// ---------------------------------------------------------------------------
// Response headers
// ---------------------------------------------------------------------------

/// The header [name] of [response] read from its text with [decode], or
/// `null` where the response does not have it. A [FormatException] of
/// [decode] is an [IgataResponseHeaderException].
T? igataHeader<T>(
  IgataRawResponse response,
  String name,
  T Function(String text) decode,
) {
  final text = response.header(name);
  if (text == null) return null;
  return _readHeader(response, name, text, decode);
}

/// As [igataHeader], for a header the document requires: a response
/// without it throws [IgataResponseHeaderException].
T igataRequiredHeader<T>(
  IgataRawResponse response,
  String name,
  T Function(String text) decode,
) {
  final text = response.header(name);
  if (text == null) {
    throw IgataResponseHeaderException(response, name, 'missing');
  }
  return _readHeader(response, name, text, decode);
}

T _readHeader<T>(
  IgataRawResponse response,
  String name,
  String text,
  T Function(String text) decode, [
  String? path,
]) {
  try {
    return decode(text);
  } on FormatException catch (e) {
    throw IgataResponseHeaderException(
      response,
      name,
      path == null ? e.message : '${e.message}, in the part $path',
      e,
    );
  }
}

/// The header [name] an Encoding Object states of a part of [response]'s
/// body, a multipart body (OpenAPI 3.2), with [headers] (by lower-case
/// name), at [path], read from its text with [decode]; `null` where the
/// part does not have it. A [FormatException] of [decode] is a
/// [IgataResponseHeaderException].
T? igataItemHeader<T>(
  IgataRawResponse response,
  Map<String, String> headers,
  String name,
  String path,
  T Function(String text) decode,
) {
  final text = headers[name.toLowerCase()];
  if (text == null) return null;
  return _readHeader(response, name, text, decode, path);
}

/// As [igataItemHeader], for a header each part must have: a part without
/// it throws [IgataResponseHeaderException].
T igataRequiredItemHeader<T>(
  IgataRawResponse response,
  Map<String, String> headers,
  String name,
  String path,
  T Function(String text) decode,
) {
  final text = headers[name.toLowerCase()];
  if (text == null) {
    throw IgataResponseHeaderException(
      response,
      name,
      'missing in the part $path',
    );
  }
  return _readHeader(response, name, text, decode, path);
}

/// The parts of [response]'s body that a header an Encoding Object states
/// applies to, each with its path, where its content-type is [media]:
/// those named [part], or else those from the position [from] (OpenAPI
/// 3.2). None where the body is empty, or of another media type.
List<(Map<String, String>, String)> _headedParts(
  IgataRawResponse response,
  String media, {
  String? part,
  int from = 0,
}) {
  if (!igataMediaMatches(media, response.contentType ?? '')) return const [];
  final parts = _parts(response) ?? const [];
  if (part == null) {
    return [
      for (var i = from; i < parts.length; i++) (parts[i].headers, '\$[$i]'),
    ];
  }
  final named = parts.where((p) => p.name == part).toList();
  return [
    for (final (i, p) in named.indexed)
      (p.headers, named.length == 1 ? '\$.$part' : '\$.$part[$i]'),
  ];
}

/// The header [name] an Encoding Object of [response]'s body, a multipart
/// body of [media], states for the first part named [part], or the part at
/// [position], read from its text with [decode]; `null` where there is no
/// such part, or it does not have it, which, where [required], throws
/// [IgataResponseHeaderException]. A [FormatException] of [decode] is one too.
T? igataPartHeader<T>(
  IgataRawResponse response,
  String media,
  String name,
  T Function(String text) decode, {
  String? part,
  int position = 0,
  bool required = false,
}) {
  final parts = _headedParts(response, media, part: part, from: position);
  if (parts.isEmpty) return null;
  final (headers, path) = parts.first;
  return required
      ? igataRequiredItemHeader(response, headers, name, path, decode)
      : igataItemHeader(response, headers, name, path, decode);
}

/// As [igataPartHeader], the header of each part named [part], or else of
/// each from the position [from]: `null` where it does not have it.
List<T?> igataPartHeaderList<T>(
  IgataRawResponse response,
  String media,
  String name,
  T Function(String text) decode, {
  String? part,
  int from = 0,
}) => [
  for (final (headers, path) in _headedParts(
    response,
    media,
    part: part,
    from: from,
  ))
    igataItemHeader(response, headers, name, path, decode),
];

/// As [igataPartHeaderList], for a header each part must have: a part
/// without it throws [IgataResponseHeaderException].
List<T> igataRequiredPartHeaderList<T>(
  IgataRawResponse response,
  String media,
  String name,
  T Function(String text) decode, {
  String? part,
  int from = 0,
}) => [
  for (final (headers, path) in _headedParts(
    response,
    media,
    part: part,
    from: from,
  ))
    igataRequiredItemHeader(response, headers, name, path, decode),
];

/// The parts of a header's text between commas, each trimmed: `1, 2` is
/// `1` and `2`. A comma inside the JSON text of an array or object does not
/// split it (`["a","b,c"],[]` is two parts), and an empty text has none.
/// Where [lines] (`Set-Cookie`), its parts are its lines. Where [decode]
/// (OpenAPI 3.0 and 3.1), each part is percent-decoded.
List<String> igataHeaderParts(
  String text, {
  bool lines = false,
  bool decode = false,
}) {
  if (decode) {
    return [
      for (final part in igataHeaderParts(text, lines: lines))
        igataHeaderDecode(part),
    ];
  }
  if (text.trim().isEmpty) return [];
  if (lines) return text.split('\n');
  final parts = <String>[];
  var depth = 0;
  var quoted = false;
  var start = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == r'\') {
        i++;
      } else if (c == '"') {
        quoted = false;
      }
    } else if (c == '"' && depth > 0) {
      quoted = true;
    } else if (c == '[' || c == '{') {
      depth++;
    } else if (c == ']' || c == '}') {
      depth--;
    } else if (c == ',' && depth <= 0) {
      parts.add(text.substring(start, i).trim());
      start = i + 1;
    }
  }
  parts.add(text.substring(start).trim());
  return parts;
}

/// The keys and values of a header's text: its parts in pairs
/// (`R,100,G,200`), or, where [explode], its `key=value` parts
/// (`R=100,G=200`), its parts as [igataHeaderParts] makes them; each key and
/// value percent-decoded where [decode] (OpenAPI 3.0 and 3.1, whose `simple`
/// style is RFC 6570's).
Map<String, String> igataHeaderFields(
  String text, {
  bool explode = false,
  bool lines = false,
  bool decode = false,
}) {
  String dec(String s) => decode ? igataHeaderDecode(s) : s;
  final parts = igataHeaderParts(text, lines: lines);
  final fields = <String, String>{};
  if (explode) {
    for (final part in parts) {
      final i = part.indexOf('=');
      if (i < 0) throw const FormatException(r'$: expected key=value pairs');
      fields[dec(part.substring(0, i).trim())] = dec(
        part.substring(i + 1).trim(),
      );
    }
    return fields;
  }
  if (parts.length.isOdd) {
    throw const FormatException(r'$: expected keys and values');
  }
  for (var i = 0; i < parts.length; i += 2) {
    fields[dec(parts[i])] = dec(parts[i + 1]);
  }
  return fields;
}

/// A header's text, or a part of it, percent-decoded, as OpenAPI 3.0 and
/// 3.1 send it (`+` is a plus sign, percent-encoded UTF-8 its characters,
/// malformed bytes replaced); throws [FormatException] where it is not
/// percent-encoded (a `%` without two hex digits, a character that is not
/// ASCII).
String igataHeaderDecode(String text) {
  if (_notEncoded.hasMatch(text)) {
    throw const FormatException(r'$: not percent-encoded');
  }
  return Uri.decodeQueryComponent(
    text.replaceAll('+', '%2B'),
    encoding: const Utf8Codec(allowMalformed: true),
  );
}

final RegExp _notEncoded = RegExp('%(?![0-9A-Fa-f]{2})|[^\\x00-\\x7F]');

/// The JSON value of a header's text, or of a part of it, for a [kind] of
/// value: for `number` and `boolean`, the value it writes in JSON, or else
/// the text, which the value's type then rejects; for `json`, the JSON it
/// is.
Object? igataHeaderScalar(String text, String kind) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    if (kind == 'json') throw const FormatException(r'$: not JSON');
    return text;
  }
  return switch (kind) {
    'number' => json is num ? json : text,
    'boolean' => json is bool ? json : text,
    _ => json,
  };
}
