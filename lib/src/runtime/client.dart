// The igata runtime: one HttpFetch function, schema-typed operations and the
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
typedef HttpFetch = Future<RawResponse> Function(RawRequest request);

/// A request built by an operation.
final class const RawRequest({
  /// The method, as the document writes it (`GET`, `POST`, `COPY`).
  required final String method,

  /// The URL; relative (path and query only) when the client has no base URL.
  required final Uri url,

  /// Header names in lower case.
  final Map<String, String> headers = const {},

  /// The encoded body; `null` sends none.
  final Uint8List? body,

  /// The body as a stream, sent in place of [body]: the body of a
  /// [BinaryContent.stream], or a multipart body with a part of one, its
  /// length in `content-length` where it is known. It can be read once.
  final Stream<List<int>>? bodyStream,

  /// Whether the response's body is to be returned as it arrives, as
  /// [RawResponse.bodyStream]: an operation that reads its response as a
  /// stream (`text/event-stream`, JSON Lines) asks for it.
  final bool streamResponse = false,

  /// What the client passes to its [HttpFetch] with the request
  /// ([IgataClient.withContext]): a Dio `CancelToken`, a timeout, a trace ID.
  /// The runtime does not read it.
  final Object? context,
}) {
  /// A copy with other values.
  RawRequest copyWith({
    String? method,
    Uri? url,
    Map<String, String>? headers,
    Uint8List? body,
    Stream<List<int>>? bodyStream,
    bool? streamResponse,
    Object? context,
  }) => RawRequest(
    method: method ?? this.method,
    url: url ?? this.url,
    headers: headers ?? this.headers,
    body: body ?? this.body,
    bodyStream: bodyStream ?? this.bodyStream,
    streamResponse: streamResponse ?? this.streamResponse,
    context: context ?? this.context,
  );

  @override
  String toString() => 'RawRequest($method $url)';
}

/// A response, as an HttpFetch returns it. Header names are compared in
/// lower case.
final class RawResponse({
  /// The status code.
  required final int statusCode,
  Map<String, List<String>> headers = const {},
  Uint8List? body,

  /// The body as it arrives, in place of [body], where the request asked
  /// for it ([RawRequest.streamResponse]). It can be read once.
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
  String? header(String name) {
    final values = headers[name.toLowerCase()];
    return values == null || values.isEmpty ? null : values.join(', ');
  }

  /// The media type of the body (`content-type`), or `null`.
  String? get contentType => header('content-type');

  @override
  String toString() =>
      'RawResponse($statusCode, '
      '${bodyStream == null ? '${body.length} bytes' : 'stream'})';
}

/// An operation of the API whose schema is [TSchema], with the result [R].
///
/// Generated operations implement it through their schema's sealed base
/// class, so a client of one schema cannot send another schema's operations.
abstract interface class ApiOperation<TSchema, R> {
  /// The method (`GET`, `POST`, …).
  String get method;

  /// The path's segments, each percent-encoded.
  List<String> get pathSegments;

  /// The query parameters, decoded, in the order they are sent.
  Map<String, List<String>> get queryParametersAll;

  /// The request for [baseUrl] (a relative URL when it is `null`).
  RawRequest toRawRequest(Uri? baseUrl);

  /// The result for [response]: one variant per documented status.
  R decodeResponse(RawResponse response);

  /// Whether [decodeResponse] reads [response]'s body as a stream, as it
  /// arrives ([RawResponse.bodyStream]); where it does not, a client reads a
  /// body stream whole first.
  bool readsStream(RawResponse response);
}

/// An operation of a safe method (GET, HEAD, OPTIONS, TRACE, QUERY).
abstract interface class QueryOperation<TSchema, R>
    implements ApiOperation<TSchema, R>;

/// An operation of any other method.
abstract interface class MutationOperation<TSchema, R>
    implements ApiOperation<TSchema, R>;

/// The send of a client, which [IgataClient.withSend] wraps: it sends one
/// operation and returns its result.
typedef IgataSend<TSchema> = Future<R> Function<R>(
  ApiOperation<TSchema, R> operation,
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
  const factory({Uri? baseUrl, required HttpFetch fetch}) =
      _HttpClient<TSchema>;

  /// A client that answers each operation with [handler], without HTTP.
  ///
  /// [handler] receives the operation as the schema's sealed type, so a
  /// `switch` over it is checked for exhaustiveness. It returns the
  /// operation's result, or a [RawResponse] that the operation decodes.
  /// [withFetch], [withHeaders] and [withContext] return it as it is;
  /// [withSend] wraps it.
  const factory fake(FutureOr<Object?> Function(TSchema operation) handler) =
      _FakeClient<TSchema>;

  /// The URL the operations' paths are appended to, or `null`: relative
  /// URLs, or an [IgataClient.fake] client.
  Uri? get baseUrl;

  /// Sends [operation] and returns its result.
  Future<R> send<R>(ApiOperation<TSchema, R> operation);

  /// This client sending through the [HttpFetch] [wrap] makes of its own:
  /// to add authentication, retries or logging to some requests.
  IgataClient<TSchema> withFetch(HttpFetch Function(HttpFetch next) wrap);

  /// This client sending [headers] (names in any case) with each request,
  /// over the operation's own of the same name; headers of an earlier
  /// [withHeaders] stay but where these name them.
  IgataClient<TSchema> withHeaders(Map<String, String> headers);

  /// This client passing [context] to its [HttpFetch] with each request,
  /// as [RawRequest.context], in place of an earlier [withContext]'s;
  /// `null` passes none.
  IgataClient<TSchema> withContext(Object? context);

  /// This client sending each operation through the send [wrap] makes of
  /// its own: to retry the [QueryOperation]s, or to cache results by the
  /// operation, which is equal by its fields. The other `with` methods keep
  /// it.
  IgataClient<TSchema> withSend(
    IgataSend<TSchema> Function(IgataSend<TSchema> next) wrap,
  ) => _WrappedClient(this, wrap);
}

/// A client that sends through an [HttpFetch].
final class _HttpClient<TSchema> extends IgataClient<TSchema> {
  const new({Uri? baseUrl, required HttpFetch fetch})
    : this._(baseUrl, fetch, const {}, null);

  const new _(this.baseUrl, this._fetch, this._headers, this._context)
    : super._();

  @override
  final Uri? baseUrl;

  final HttpFetch _fetch;

  /// The headers of [withHeaders], by lower-case name.
  final Map<String, String> _headers;

  final Object? _context;

  @override
  Future<R> send<R>(ApiOperation<TSchema, R> operation) async {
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
    HttpFetch? fetch,
    Map<String, String>? headers,
    Object? context = _keep,
  }) => _HttpClient._(
    baseUrl,
    fetch ?? _fetch,
    headers ?? _headers,
    identical(context, _keep) ? _context : context,
  );

  @override
  IgataClient<TSchema> withFetch(HttpFetch Function(HttpFetch next) wrap) =>
      _with(fetch: wrap(_fetch));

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

/// The context [_HttpClient._with] keeps.
const Object _keep = Object();

/// A client that answers with a handler, without HTTP.
final class _FakeClient<TSchema> extends IgataClient<TSchema> {
  const new(this._handler) : super._();

  final FutureOr<Object?> Function(TSchema operation) _handler;

  @override
  Uri? get baseUrl => null;

  @override
  Future<R> send<R>(ApiOperation<TSchema, R> operation) async {
    final answer = await _handler(operation as TSchema);
    if (answer is R) return answer;
    if (answer is RawResponse) {
      return operation.decodeResponse(await _readable(operation, answer));
    }
    throw StateError(
      'IgataClient.fake: the handler answered $operation '
      'with ${answer.runtimeType}, not its result or a RawResponse',
    );
  }

  @override
  IgataClient<TSchema> withFetch(HttpFetch Function(HttpFetch next) wrap) =>
      this;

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
  Future<R> send<R>(ApiOperation<TSchema, R> operation) => _send(operation);

  @override
  IgataClient<TSchema> withFetch(HttpFetch Function(HttpFetch next) wrap) =>
      _WrappedClient(_inner.withFetch(wrap), _wrap);

  @override
  IgataClient<TSchema> withHeaders(Map<String, String> headers) =>
      _WrappedClient(_inner.withHeaders(headers), _wrap);

  @override
  IgataClient<TSchema> withContext(Object? context) =>
      _WrappedClient(_inner.withContext(context), _wrap);
}

/// [response], its body stream read whole where [operation] does not read
/// it as a stream.
Future<RawResponse> _readable(
  ApiOperation<Object?, Object?> operation,
  RawResponse response,
) async {
  final stream = response.bodyStream;
  if (stream == null || operation.readsStream(response)) return response;
  final bytes = BytesBuilder(copy: false);
  await stream.forEach(bytes.add);
  return RawResponse(
    statusCode: response.statusCode,
    headers: response.headers,
    body: bytes.takeBytes(),
  );
}

/// The result of an operation: each generated `<Op>Result` implements it,
/// [T] the data of its documented 2xx responses.
abstract interface class ApiResult<T> {
  /// The response.
  RawResponse get response;

  /// The status code.
  int get status;

  /// The data of a documented 2xx response; throws [ApiStatusException]
  /// for any other.
  T get dataOrThrow;
}

/// The result of an operation whose documented 2xx responses have data:
/// [T] is not `void`, `Never` or `Null`.
abstract interface class ApiDataResult<T> implements ApiResult<T> {
  /// The data of a documented 2xx response, or `null` for any other.
  T? get dataOrNull;
}

/// [ApiResult.dataOrThrow] of a result to come.
extension ApiResultFutureX<T> on Future<ApiResult<T>> {
  /// The result's [ApiResult.dataOrThrow].
  Future<T> get dataOrThrow async => (await this).dataOrThrow;
}

/// [ApiDataResult.dataOrNull] of a result to come.
extension ApiDataResultFutureX<T> on Future<ApiDataResult<T>> {
  /// The result's [ApiDataResult.dataOrNull].
  Future<T?> get dataOrNull async => (await this).dataOrNull;
}

/// A result [ApiResult.dataOrThrow] throws for: each generated
/// `<Op>ResultOther` implements it, every variant but the documented 2xx
/// ones. So `result is! ApiOtherResult` is whether `dataOrThrow` returns,
/// whatever the operation.
abstract interface class ApiOtherResult {
  /// The response.
  RawResponse get response;

  /// The status code.
  int get status;
}

/// A result whose status [ApiStatusException.result] does not give the data
/// asked for (`dataOrThrow`).
final class const ApiStatusException<R extends ApiOtherResult>(
  /// The result, one of the operation's others.
  final R result,
) implements Exception {
  /// The response.
  RawResponse get response => result.response;

  /// The status code.
  int get statusCode => response.statusCode;

  @override
  String toString() => 'ApiStatusException: status $statusCode';
}

/// A response body that cannot be read as the document says: JSON that does
/// not parse, or a value its type does not admit.
final class const ResponseBodyException(
  /// The response.
  final RawResponse response,

  /// What went wrong.
  final String message, [

  /// The underlying error (a [FormatException]), if any.
  final Object? cause,
]) implements Exception {
  @override
  String toString() =>
      'ResponseBodyException (status ${response.statusCode}): $message';
}

/// A response header that cannot be read as the document says: one it
/// requires that the response does not have, or a text its type does not
/// admit.
final class const ResponseHeaderException(
  /// The response.
  final RawResponse response,

  /// The header's name, as the document writes it.
  final String header,

  /// What went wrong.
  final String message, [

  /// The underlying error (a [FormatException]), if any.
  final Object? cause,
]) implements Exception {
  @override
  String toString() =>
      'ResponseHeaderException (status ${response.statusCode}, $header): '
      '$message';
}

/// A path parameter the URL cannot carry: `""`, `.` or `..`, which would
/// reach another endpoint. Thrown before anything is sent.
final class PathParameterError(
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
/// and `..` throw [PathParameterError]. A URL reads `%2e`, which a reserved
/// value keeps, as a dot.
String igataPathSegment(String name, String encoded, Object? value) {
  final dots = encoded.replaceAll(_dot, '.');
  if (dots.isEmpty || dots == '.' || dots == '..') {
    throw PathParameterError(name, value);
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

/// Whether [actual] (a response's content-type) is of [documented], a media
/// type or a range (`image/*`, `*/*`).
bool igataMediaMatches(String documented, String actual) {
  final d = igataEssence(documented);
  final a = igataEssence(actual);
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
final class BinaryContent {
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
    if (other is! BinaryContent ||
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
    return 'BinaryContent(${length ?? '?'} bytes$name$type)';
  }
}

/// The body [content] sends: its bytes, or its stream, whose length, where
/// it is known, goes in [headers] as `content-length`.
(Uint8List?, Stream<List<int>>?) igataBinaryBody(
  BinaryContent content,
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
final class MultipartPart {
  /// A text part.
  const new text(this.name, String this.text, {this.contentType})
    : content = null,
      filename = null;

  /// A file part of [content]: its file name, or `blob`, and its media
  /// type, or else [contentType], or else `application/octet-stream`.
  new file(this.name, BinaryContent this.content, {String? contentType})
    : text = null,
      filename = content.filename ?? 'blob',
      contentType =
          content.contentType ?? contentType ?? 'application/octet-stream';

  /// The field name; `null` for a part by position (an item of a multipart
  /// body that is an array, OpenAPI 3.2), which has no
  /// `content-disposition` but a file part's `attachment` one, for its file
  /// name.
  final String? name;

  /// The text of a text part.
  final String? text;

  /// The content of a file part.
  final BinaryContent? content;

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
  List<MultipartPart> parts,
  String name,
  Object? value, {
  String? contentType,
}) {
  void one(Object? v) {
    switch (v) {
      case null:
        return;
      case BinaryContent():
        parts.add(MultipartPart.file(name, v, contentType: contentType));
      case String():
        parts.add(MultipartPart.text(name, v, contentType: contentType));
      case num() || bool():
        parts.add(MultipartPart.text(name, '$v', contentType: contentType));
      default:
        parts.add(
          MultipartPart.text(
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
  List<MultipartPart> parts,
  String name,
  Object? value, {
  String style = 'form',
  bool explode = true,
}) {
  if (value is BinaryContent ||
      (value is List<Object?> && value.any((v) => v is BinaryContent))) {
    igataMultipartField(parts, name, value);
    return;
  }
  final pairs = <(String, String)>[];
  igataQueryParameter(pairs, name, value, style: style, explode: explode);
  for (final (k, v) in pairs) {
    parts.add(
      MultipartPart.text(Uri.decodeComponent(k), Uri.decodeComponent(v)),
    );
  }
}

/// The parts of a multipart body that is an array (OpenAPI 3.2) from its
/// JSON-like [items], one by position each: binary content a file, a
/// string, number or boolean a text part, any other value (`null` too) its
/// JSON text with `content-type: application/json`. Each part has the
/// media type of its position in [prefix], or past them [rest], where it
/// names one.
List<MultipartPart> igataMultipartItems(
  List<Object?> items, {
  List<String?> prefix = const [],
  String? rest,
}) => [
  for (final (i, item) in items.indexed)
    if (i < prefix.length ? prefix[i] : rest case final type)
      switch (item) {
        BinaryContent() => MultipartPart.file(null, item, contentType: type),
        String() => MultipartPart.text(null, item, contentType: type),
        num() || bool() => MultipartPart.text(null, '$item', contentType: type),
        _ => MultipartPart.text(
          null,
          jsonEncode(item),
          contentType: type ?? 'application/json',
        ),
      },
];

/// A multipart body and its content-type (with the boundary) for
/// [mediaType] (`multipart/form-data`, `multipart/mixed`, …): bytes, or,
/// where a part is a stream, a stream, whose length is known where every
/// part's is.
(BinaryContent, String) igataMultipartBody(
  String mediaType,
  List<MultipartPart> parts, {
  String? boundary,
}) {
  final b = boundary ?? _boundary();
  final segments = <BinaryContent>[];
  final out = BytesBuilder(copy: false);
  void line(String text) => out.add(utf8.encode('$text\r\n'));
  for (final part in parts) {
    line('--$b');
    final name = part.name;
    final content = part.content;
    if (content != null) {
      final filename = 'filename="${_quote(part.filename!)}"';
      line(
        name == null
            ? 'content-disposition: attachment; $filename'
            : 'content-disposition: form-data; name="${_quote(name)}"; '
                  '$filename',
      );
      line('content-type: ${part.contentType}');
      line('');
      if (content.bytes case final bytes?) {
        out.add(bytes);
      } else {
        segments
          ..add(BinaryContent(out.takeBytes()))
          ..add(content);
      }
      line('');
    } else {
      if (name != null) {
        line('content-disposition: form-data; name="${_quote(name)}"');
      }
      final type = part.contentType;
      if (type != null) line('content-type: $type');
      line('');
      out.add(utf8.encode(part.text!));
      line('');
    }
  }
  line('--$b--');
  final type = '$mediaType; boundary=$b';
  final last = BinaryContent(out.takeBytes());
  if (segments.isEmpty) return (last, type);
  segments.add(last);
  final known = segments.every((s) => s.length != null);
  return (
    BinaryContent.stream(
      _concat(segments),
      length: known ? segments.fold<int>(0, (n, s) => n + s.length!) : null,
    ),
    type,
  );
}

Stream<List<int>> _concat(List<BinaryContent> segments) async* {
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
/// Throws [ResponseBodyException] when it is not JSON.
Object? igataReadJson(RawResponse response) {
  if (response.body.isEmpty) return null;
  final String text;
  try {
    text = utf8.decode(response.body);
  } on FormatException catch (e) {
    throw ResponseBodyException(response, 'body is not UTF-8', e);
  }
  try {
    return jsonDecode(text);
  } on FormatException catch (e) {
    throw ResponseBodyException(response, 'body is not valid JSON', e);
  }
}

/// The body of [response] as text (UTF-8, malformed bytes replaced).
String igataReadText(RawResponse response) =>
    utf8.decode(response.body, allowMalformed: true);

/// Decodes a body with [decode], turning its [FormatException] into a
/// [ResponseBodyException] for [response].
T igataDecodeBody<T>(RawResponse response, T Function() decode) {
  try {
    return decode();
  } on FormatException catch (e) {
    throw ResponseBodyException(response, e.message, e);
  }
}

/// The fields of [response]'s body, a multipart body, as a JSON-like
/// object: each part by the `name` of its `content-disposition`, read as
/// [fields] says of its name, or [other] says (see [_partValue]); several
/// parts of a name, or one of a name read as a list (`text[]`), are a
/// list. `null` where the body is empty. Throws [ResponseBodyException]
/// where the body is not multipart, a part has no name, or one read as
/// JSON is not.
Map<String, Object?>? igataPartFields(
  RawResponse response, {
  Map<String, String> fields = const {},
  String other = 'any',
}) {
  final parts = _parts(response);
  if (parts == null) return null;
  final values = <String, List<Object?>>{};
  for (final part in parts) {
    final name =
        part.name ??
        (throw ResponseBodyException(response, 'a part without a name'));
    final reading = fields[name] ?? other;
    final list = values[name] ??= [];
    final kind = reading.endsWith('[]')
        ? reading.substring(0, reading.length - 2)
        : reading;
    list.add(_partValue(response, part, kind, '\$.$name[${list.length}]'));
  }
  return {
    for (final MapEntry(:key, value: list) in values.entries)
      key: list.length == 1 && !(fields[key] ?? other).endsWith('[]')
          ? list.single
          : list,
  };
}

/// The items of [response]'s body, a multipart body that is an array
/// (OpenAPI 3.2), as a JSON-like list: its parts by position, each read as
/// its position in [prefix], or past them [rest], says (see
/// [_partValue]). `null` where the body is empty. Throws
/// [ResponseBodyException] where the body is not multipart, or a part read
/// as JSON is not.
List<Object?>? igataPartItems(
  RawResponse response, {
  List<String> prefix = const [],
  String rest = 'any',
}) {
  final parts = _parts(response);
  if (parts == null) return null;
  return [
    for (final (i, part) in parts.indexed)
      _partValue(
        response,
        part,
        i < prefix.length ? prefix[i] : rest,
        '\$[$i]',
      ),
  ];
}

/// A part of a multipart response: its name, media type and bytes.
typedef _Part = ({String? name, String? contentType, Uint8List body});

/// The value of [part] read as [kind] says: `bytes` its bytes; `text` its
/// text (UTF-8, malformed bytes replaced); `json` its text as JSON; `any`
/// its text as JSON where its media type is JSON, its text where it is text
/// or it has none, and else its bytes. [path] is the part's, for messages.
Object? _partValue(RawResponse response, _Part part, String kind, String path) {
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
  final text = utf8.decode(part.body, allowMalformed: true);
  if (read == 'text') return text;
  try {
    return jsonDecode(text);
  } on FormatException catch (e) {
    throw ResponseBodyException(response, '$path: not valid JSON', e);
  }
}

/// The parts of [response]'s body, a multipart body, split at the boundary
/// its `content-type` names; `null` where the body is empty. Throws
/// [ResponseBodyException] where it is not a multipart body.
List<_Part>? _parts(RawResponse response) {
  final body = response.body;
  if (body.isEmpty) return null;
  final boundary = _parameter(response.contentType ?? '', 'boundary');
  if (boundary == null) {
    throw ResponseBodyException(
      response,
      'a multipart body without a boundary',
    );
  }
  // Each byte one character, so that indexes in it are the body's.
  final text = latin1.decode(body);
  final delimiter = '--$boundary';
  final parts = <_Part>[];
  // Where the next delimiter starts: the body's start, or past a preamble.
  var start = text.startsWith(delimiter)
      ? 0
      : switch (text.indexOf('\r\n$delimiter')) {
          -1 => null,
          final i => i + 2,
        };
  while (start != null) {
    final after = start + delimiter.length;
    if (text.startsWith('--', after)) return parts;
    // The delimiter's line, the header lines up to an empty one (none
    // where the part has none), the body up to the next delimiter.
    final line = text.indexOf('\r\n', after);
    final split = line < 0 ? -1 : text.indexOf('\r\n\r\n', line);
    final end = split < 0 ? -1 : text.indexOf('\r\n$delimiter', split + 4);
    if (end < 0) break;
    String? name;
    String? contentType;
    final headers = text.substring(line, split);
    for (final header in _headerLine.allMatches(headers)) {
      final value = utf8.decode(
        latin1.encode(header[2]!.trim()),
        allowMalformed: true,
      );
      switch (header[1]!.trim().toLowerCase()) {
        case 'content-type':
          contentType = value;
        case 'content-disposition':
          name = _parameter(value, 'name')
              ?.replaceAll('%0D', '\r')
              .replaceAll('%0A', '\n')
              .replaceAll('%22', '"');
      }
    }
    parts.add((
      name: name,
      contentType: contentType,
      body: Uint8List.sublistView(body, split + 4, end),
    ));
    start = end + 2;
  }
  throw ResponseBodyException(
    response,
    'a multipart body without its closing delimiter',
  );
}

/// A header's line: its name and value.
final RegExp _headerLine = RegExp(r'^([^:\r\n]*):(.*)$', multiLine: true);

/// The value of the parameter [name] of a header's [value]
/// (`form-data; name="a"`), unquoted; `null` where it has none.
String? _parameter(String value, String name) {
  final match = RegExp(
    '(?:^|;)\\s*$name\\s*=\\s*(?:"([^"]*)"|([^;\\s]*))',
    caseSensitive: false,
  ).firstMatch(value);
  return match == null ? null : match[1] ?? match[2];
}

// ---------------------------------------------------------------------------
// Streams
// ---------------------------------------------------------------------------

/// An event of a `text/event-stream` body, as the HTML standard reads it.
final class const ServerSentEvent(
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
      other is ServerSentEvent &&
      other.data == data &&
      other.event == event &&
      other.id == id &&
      other.retry == retry;

  @override
  int get hashCode => Object.hash(data, event, id, retry);

  @override
  String toString() => 'ServerSentEvent(${jsonEncode(toJson())})';
}

/// The bytes of [response]'s body, as they arrive.
Stream<List<int>> _bodyBytes(RawResponse response) =>
    response.bodyStream ?? Stream.value(response.body);

/// The text of [response]'s body, as it arrives; bytes that are not UTF-8
/// end it with a [ResponseBodyException].
Stream<String> _utf8(RawResponse response) async* {
  try {
    await for (final text in utf8.decoder.bind(_bodyBytes(response))) {
      yield text;
    }
  } on FormatException catch (e) {
    throw ResponseBodyException(response, 'body is not UTF-8', e);
  }
}

/// The parts of [text] between [separator]s, each once it has ended.
Stream<String> _split(Stream<String> text, String separator) async* {
  final part = StringBuffer();
  await for (final chunk in text) {
    var start = 0;
    for (
      var end = chunk.indexOf(separator);
      end >= 0;
      end = chunk.indexOf(separator, start)
    ) {
      part.write(chunk.substring(start, end));
      yield '$part';
      part.clear();
      start = end + 1;
    }
    part.write(chunk.substring(start));
  }
  yield '$part';
}

/// The JSON values of [response]'s body, a JSON sequence, as they arrive:
/// one per line (JSON Lines, NDJSON), or, where [records], one after each
/// record separator (JSON text sequences); white space alone is none. A
/// body that is not UTF-8, or a value that is not JSON, ends the stream with
/// a [ResponseBodyException].
Stream<Object?> igataJsonItems(
  RawResponse response, {
  bool records = false,
}) async* {
  var i = 0;
  final texts = _split(_utf8(response), records ? '\u001E' : '\n');
  await for (final text in texts) {
    if (text.trim().isEmpty) continue;
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException catch (e) {
      throw ResponseBodyException(response, '\$[$i]: not valid JSON', e);
    }
    i++;
    yield json;
  }
}

/// The events of [response]'s body, a `text/event-stream`, as they arrive,
/// read as the HTML standard reads them: UTF-8 (malformed bytes replaced, a
/// leading byte order mark dropped) in lines; an event at each empty line
/// after `data`.
Stream<ServerSentEvent> igataEvents(RawResponse response) async* {
  final data = StringBuffer();
  var event = '';
  var id = '';
  int? retry;
  // The decoder drops a leading byte order mark.
  final lines = const LineSplitter().bind(
    const Utf8Decoder(allowMalformed: true).bind(_bodyBytes(response)),
  );
  await for (final line in lines) {
    if (line.isEmpty) {
      if (data.isNotEmpty) {
        final text = '$data';
        yield ServerSentEvent(
          text.substring(0, text.length - 1),
          event: event.isEmpty ? null : event,
          id: id.isEmpty ? null : id,
          retry: retry,
        );
      }
      data.clear();
      event = '';
      retry = null;
      continue;
    }
    if (line.startsWith(':')) continue;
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
  }
}

final RegExp _digits = RegExp(r'^[0-9]+$');

/// [items], the JSON values of [response]'s body, decoded with [decode],
/// each at `$[i]`; a [FormatException] of [decode] ends the stream with a
/// [ResponseBodyException].
Stream<T> igataItems<T>(
  RawResponse response,
  Stream<Object?> items,
  T Function(Object? json, String path) decode,
) async* {
  var i = 0;
  await for (final item in items) {
    final T value;
    try {
      value = decode(item, '\$[${i++}]');
    } on FormatException catch (e) {
      throw ResponseBodyException(response, e.message, e);
    }
    yield value;
  }
}

/// Whether [response] is read as a stream: as the first of [media] (each a
/// media type and whether it is read as one) its content-type matches, or
/// else as the first.
bool igataReadsStream(RawResponse response, List<(String, bool)> media) {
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

// ---------------------------------------------------------------------------
// Response headers
// ---------------------------------------------------------------------------

/// The header [name] of [response] read from its text with [decode], or
/// `null` where the response does not have it. A [FormatException] of
/// [decode] is a [ResponseHeaderException].
T? igataHeader<T>(
  RawResponse response,
  String name,
  T Function(String text) decode,
) {
  final text = response.header(name);
  if (text == null) return null;
  return _readHeader(response, name, text, decode);
}

/// As [igataHeader], for a header the document requires: a response
/// without it throws [ResponseHeaderException].
T igataRequiredHeader<T>(
  RawResponse response,
  String name,
  T Function(String text) decode,
) {
  final text = response.header(name);
  if (text == null) throw ResponseHeaderException(response, name, 'missing');
  return _readHeader(response, name, text, decode);
}

T _readHeader<T>(
  RawResponse response,
  String name,
  String text,
  T Function(String text) decode,
) {
  try {
    return decode(text);
  } on FormatException catch (e) {
    throw ResponseHeaderException(response, name, e.message, e);
  }
}

/// The parts of a header's text between commas, each trimmed: `1, 2` is
/// `1` and `2`. A comma inside the JSON text of an array or object does not
/// split it (`["a","b,c"],[]` is two parts), and an empty text has none.
/// Where [decode] (OpenAPI 3.0 and 3.1), each part is percent-decoded.
List<String> igataHeaderParts(String text, {bool decode = false}) {
  if (decode) {
    return [for (final part in igataHeaderParts(text)) igataHeaderDecode(part)];
  }
  if (text.trim().isEmpty) return [];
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
/// (`R=100,G=200`); each key and value percent-decoded where [decode]
/// (OpenAPI 3.0 and 3.1, whose `simple` style is RFC 6570's).
Map<String, String> igataHeaderFields(
  String text, {
  bool explode = false,
  bool decode = false,
}) {
  String dec(String s) => decode ? igataHeaderDecode(s) : s;
  final parts = igataHeaderParts(text);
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
