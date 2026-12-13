# Client

```dart
import 'package:http/http.dart' as http;

import 'api/api.dart';
import 'api/http_fetch.dart';

final api = ApiClient(
  baseUrl: ApiServers.server1(),
  fetch: httpFetch(http.Client()),
);

Future<Pet> fetchPet(int id) => api.getPet(id: id, include: 'owner').dataOrThrow;
```

The generated operations run on the runtime, `client.dart`: one file that imports only `dart:async`, `dart:convert`, `dart:math` and `dart:typed_data`. It declares what the operations are written against (`ApiOperation`, `HttpFetch`, `RawRequest`, `RawResponse`, `BinaryContent`, the bytes they send, and `ServerSentEvent`, an event they read), the client that sends them (`IgataClient`, which the generated code names `ApiClient` for its document), what every result is (`ApiResult`, `ApiDataResult`), the exceptions, and the functions the generated code calls to build requests and read responses (`joinApiUri` and those named `igata…`). [Recipes](recipes.md) shows authentication, timeouts, cancellation, retries and caching with each adapter.

## `HttpFetch`

```dart
typedef HttpFetch = Future<RawResponse> Function(RawRequest request);
```

Every request goes through one function, which sends a `RawRequest` and returns the `RawResponse`; any HTTP library can provide it.

- `RawRequest` has `method` (as the document writes it: `GET`, `COPY`), `url` (a `Uri`: absolute, or only the path and query when the client has no base URL), `headers` (lower-case names), `body` (`Uint8List`, or `null` for none) and `bodyStream` (a `Stream<List<int>>` sent in place of `body`: a body of a `BinaryContent.stream`, or a multipart body with a part of one, its length in `content-length` where it is known; see [Binary content](#binary-content)), `streamResponse` (`true` asks for the response's body as a stream, see [Streams](#streams)), `context` (any value the client passes to the `HttpFetch` with the request, see [`withContext`](#apiclient): a dio `CancelToken`, a timeout, a trace ID; the runtime does not read it), and `copyWith`. It is a plain value, so a wrapper may change it or send it again, but one with a `bodyStream`, which can be read once. Its `toString` is `RawRequest(GET https://api.example.com/pets/1)`.
- `RawResponse` has `statusCode`, `headers` (by lower-case name, a list of values each, since a header may be sent several times), `body` (`Uint8List`, empty when there is none) and `bodyStream` (a `Stream<List<int>>` of the body as it arrives, in place of `body`, where the request asked for it with `streamResponse`; it can be read once). `header(name)` joins a header's values with `, `, and `contentType` is `header('content-type')`. Its `toString` is `RawResponse(200, 12 bytes)`, or `RawResponse(200, stream)`.

Authentication, retries, logging and timeouts are a wrapper around it:

```dart
HttpFetch withToken(HttpFetch fetch, Future<String> Function() token) =>
    (request) async => fetch(
      request.copyWith(
        headers: {'authorization': 'Bearer ${await token()}', ...request.headers},
      ),
    );
```

The wrapper puts its header before the request's, so that a request that already has one keeps it: the headers of [`withHeaders`](#apiclient) are in the request before the `HttpFetch` is called, and `api.withHeaders({'authorization': 'Bearer other'})` sends that one.

## Adapters

`igata init -a <adapter>` writes an `HttpFetch` over an HTTP library next to the runtime. It is yours, as the runtime is (see [Owning the runtime](#owning-the-runtime)).

| Adapter | File | Function | Notes |
| --- | --- | --- | --- |
| `dart_io` | `io_fetch.dart` | `ioFetch(HttpClient client)` | needs an absolute URL: give the `ApiClient` a `baseUrl` |
| `http` | `http_fetch.dart` | `httpFetch(http.Client client)` | needs `http`, and an absolute URL; `package:http` joins the values of a header sent several times into one |
| `dio` | `dio_fetch.dart` | `dioFetch(Dio dio)` | needs `dio` 5.8 or later; an `ApiClient` without `baseUrl` sends relative URLs, which dio puts under its own `BaseOptions.baseUrl`; every status is returned as a response (`validateStatus: (_) => true`), and the body is read as bytes; a `CancelToken` as the request's `context` (`api.withContext(token)`) is the request's `cancelToken`, and any other context is none |

Each sends a `bodyStream` as it arrives (dart:io `addStream`, `http.StreamedRequest`, dio's `Stream` data), with the `content-length` the request has, or else chunked, and, where the request has `streamResponse`, returns the body as it arrives, as `bodyStream` (dart:io's `HttpClientResponse`, `http.StreamedResponse`'s `stream`, dio's `ResponseType.stream`). An adapter for another library is a function of that shape: send `request.method` to `request.url` with `request.headers` and `request.body` or `request.bodyStream`, and return the status, headers and body bytes, or the body as `bodyStream` where `request.streamResponse` is `true` (an adapter that returns the bytes there works too, but gives a stream only once the body has ended).

## `ApiClient`

```dart
typedef ApiClient = IgataClient<ApiSchema>; // in operations.igata.dart

const factory IgataClient({Uri? baseUrl, required HttpFetch fetch});
const factory IgataClient.fake(FutureOr<Object?> Function(TSchema operation) handler);
```

`operations.igata.dart` names the runtime's `IgataClient` for its document: `ApiClient` (`<Name>Client`, `Api` being the `--name` option) is `IgataClient<ApiSchema>`, so `ApiClient(…)` and `ApiClient.fake(…)` make one, and a class that sends the API's operations takes an `ApiClient` whether it is real or fake. The operations are methods of it (see [Operations](#operations)).

- `ApiClient(baseUrl: …, fetch: …)` sends through `fetch`. `send(operation)` builds the operation's request with the base URL (`toRawRequest`), adds the client's headers and context (below), passes it to `fetch`, reads a `bodyStream` whole where the operation does not read the response as a stream (`readsStream`), and returns the result the operation reads from the response (`decodeResponse`).
- `ApiClient.fake(handler)` answers without HTTP (see [Tests](#tests)).
- `baseUrl` is where the operations' paths go (see [URL](#url)), but for an operation with servers of its own, which names its `server` (see [Servers](#servers)). `null` sends relative URLs, for an `HttpFetch` that resolves them (dio with its own base URL); a fake's is `null`.
- `ApiClient` sends only the operations of its document: each document's operations extend one sealed class, `ApiOperationBase`, and `ApiSchema` is `ApiOperationBase<Object?>`, so another document's operation does not compile, nor does a client of another document (`AuthClient`, of `--name Auth`) stand in for it. Documents generated with a shared runtime (`--client`) share `IgataClient`.

Each `with` method returns a client that sends otherwise; each keeps what the others set, so they chain in any order, for one request (`api.withHeaders({…}).getPet(id: 1)`) or for a client to keep:

| Method | The client returned |
| --- | --- |
| `withOrigin(origin)` | has the scheme, host and port of `origin` (none where `origin` has none, whatever the base URL's), keeping the base URL's path and query (a staging host for the same API) |
| `withBaseUrl(baseUrl)` | has another base URL, or none |
| `withFetch((next) => …)` | sends through the `HttpFetch` the function makes of the client's own, `next` (authentication, logging, a retry of some requests) |
| `withHeaders(headers)` | sends `headers` with each request (names in any case, sent in lower case), over the operation's own of the same name (`accept`); the headers of an earlier `withHeaders` stay, but where these name them |
| `withContext(context)` | passes `context` to its `HttpFetch` as each request's `RawRequest.context`, in place of an earlier `withContext`'s; `withContext(null)` passes none |
| `withSend((next) => …)` | sends each operation through the send the function makes of the client's own, `next`: an `IgataSend<ApiSchema>`, `Future<R> Function<R>(ApiOperation<ApiSchema, R> operation)` (a retry of the `QueryOperation`s only, a cache keyed by the operation); the other `with` methods keep it, and a later `withSend` wraps an earlier one |

- The headers and context are added to the request once, as it is sent: `withHeaders({'x-trace': '1'}).withHeaders({'x-trace': '2'})` sends `2`. An `HttpFetch` of `withFetch` sees the request with them.
- A fake's `withOrigin`, `withBaseUrl`, `withFetch`, `withHeaders` and `withContext` return the fake itself, so code that calls them runs against it unchanged; its `withSend` wraps it, as a real client's.
- Dart has no generic function literal, so the function of `withSend` returns a local function:

```dart
final retrying = api.withSend((next) {
  Future<R> send<R>(ApiOperation<ApiSchema, R> operation) async {
    if (operation is! QueryOperation) return next(operation);
    try {
      return await next(operation);
    } on SocketException {
      return next(operation);
    }
  }

  return send;
});
```

## Operations

For each operation the document declares under `paths`, `operations.igata.dart` has:

- **A class**, `GetPetOperation`, named after the operation (see [types](types.md#names)), with a `const` constructor whose named arguments are, where the operation has servers of its own, `server` (see [Servers](#servers)), its parameters, its body (`body`) and, where the body can be sent as more than one media type, `contentType` (see [Headers and bodies](#headers-and-bodies)), the required ones `required`. It extends `ApiOperationBase<GetPetResult>` and implements `QueryOperation` for the safe methods (`GET`, `HEAD`, `OPTIONS`, `TRACE`, `QUERY`) or `MutationOperation` for the others, which a client wrapper can tell apart (to cache or retry only queries).
- `method`, `pathSegments` (each percent-encoded), `queryParametersAll` (the query's names and decoded values, in the order they are sent), and `canonicalKey`: the method, path and query, without the host or the base URL's path (`GET /pets/1?include=owner`), for logs and keys outside the program. It leaves out the headers, the cookies, the body and the server, so operations that send different requests can have the same one (two `QUERY` operations with different bodies): a cache or deduplication in memory keys by the operation itself, which compares by every argument (below).
- `toRawRequest(baseUrl)`, `decodeResponse(response)` and `readsStream(response)` (whether `decodeResponse` reads the response's body as a stream, see [Streams](#streams)), which `send` calls. An operation with `server` sends to it, whatever `baseUrl` is.
- `==` and `hashCode` by its fields (lists and maps by their content, `BinaryContent` as [Binary content](#binary-content) says, a `Stream` as the same object), and `toString` (`GetPetOperation(GET /pets/1?include=owner)`).
- **A method of the extension `ApiOperations` on `ApiClient`**, named after the operation in lowerCamelCase, with the same named arguments: `api.getPet(id: 1)` is `api.send(GetPetOperation(id: 1))`.
- **A sealed result**, `GetPetResult` (see [Results](#results)).
- Where the operation has servers of its own, **their functions**, `UploadAssetServers` (see [Servers](#servers)).

A method of `additionalOperations` (3.2) is an operation too, sent with the method as the document writes it (`COPY`). The operations of `webhooks` and `callbacks`, which the API sends, are classes for the receiver (see [Webhooks and callbacks](#webhooks-and-callbacks)).

## Requests

### URL

- The base URL's path is kept, without its trailing `/`, and the operation's path goes after it: `https://api.example.com/v1` and `/pets/{id}` send `https://api.example.com/v1/pets/1`. The base URL's query is kept, before the operation's, joined with `&`.
- Without a base URL, the URL is the operation's path and query only: `/pets/1?include=owner`.
- A base URL without a scheme, as a relative server URL is (`/v2`, `//api.example.com/v2`), gives a URL as relative: `/v2/pets/1`, `//api.example.com/v2/pets/1`, for the `HttpFetch` to resolve.
- The path's own text is sent as written, but a character a path cannot hold as it is, which is percent-encoded from its UTF-8 bytes (`/bücher` is `/b%C3%BCcher`). Its `/`s are kept, a trailing one too: `/` sends `https://api.example.com/v1/`.
- What follows a `?` in a path key (OpenAI's `/responses?beta=true`) is query: OpenAPI appends the path to the server's URL, where `?` starts the query. It is sent as written, before the parameters, and is part of `queryParametersAll` and `canonicalKey`.

### Parameters

- An operation's parameters are its path item's and its own, its own replacing a path item's of the same `in` and `name` (header names compared without case, as HTTP compares them; an `in: querystring` one whatever its name, as a request has one query). Required parameters come first, each group in document order. A path parameter is required whatever its `required` says, as the path cannot be built without it. A parameter whose `in` is none of `path`, `query`, `header`, `cookie` (and `querystring` in 3.2) is left out, and so are header parameters named `Accept`, `Content-Type` or `Authorization`, as OpenAPI requires: set those in `HttpFetch` (a webhook's or callback's receiver reads them from the `RawRequest`).
- A parameter's `style` and `explode` are OpenAPI's: path `simple` (default), `label` or `matrix`; query `form` (default, exploded), `spaceDelimited`, `pipeDelimited` or `deepObject`; header `simple`; cookie `form` (default, exploded) or `cookie` (3.2, exploded by default). An array is joined by the style's delimiter, or repeated where exploded; an object is its keys and values, or `key=value` pairs where exploded (`deepObject`: `filter%5Bname%5D=n`; an object in it nests its keys, `filter%5Bowner%5D%5Bname%5D=o`, and an array in it repeats its key, `filter%5Btags%5D=a&filter%5Btags%5D=b`). A `style` that is not a string, an `explode` or `allowReserved` that is not a boolean, and an Encoding Object's `contentType` that is not a string are errors, in a parameter, a response header or an Encoding Object.
- Values are percent-encoded as RFC 6570 does, every character but the unreserved ones (letters, digits, `-`, `.`, `_`, `~`; `(` is `%28`), and the delimiters are not: `[`, `]` and `|` are encoded, as OpenAPI requires (`ids=1%7C2`). A `|` or space in a value of the `pipeDelimited` or `spaceDelimited` style is encoded as the delimiter is, so it cannot be told from it: OpenAPI leaves it to you to encode it otherwise first. `allowReserved: true` keeps the characters RFC 3986 reserves and the percent-encoded triples (`%2F`) as they are, as RFC 6570's reserved expansion does, but those OpenAPI says applications still encode where the value is, and a `%` without two hex digits (`%25`). It applies to a query parameter, and to each property of a form (`application/x-www-form-urlencoded`) its Encoding Object gives it, which keep all but `#`, which ends a query, `[` and `]`, which it may not hold, and `&`, `=` and `+`, which a form reads (`%23`, `%5B`, `%5D`, `%26`, `%3D`, `%2B`); in 3.2, where it applies wherever the style percent-encodes, also to a path parameter, which keeps all but `?`, `#`, `[` and `]` (`a/b` is `/files/a/b`), and to a cookie of the `form` style, which keeps all but `&`, `=`, `;` and `,`. Elsewhere (a header; in 3.0 and 3.1 a path or a cookie) it has no effect. A number or boolean is its text (`1`, `1.5`, `true`); an object or array inside an array or object is its JSON, but where `deepObject` nests it.
- A parameter left out (`null`) is not sent, nor is a `null` item of an array or field of an object, nor an array or object left with no item or field (`[]`, `{}`, `[null]`): RFC 6570 reads them as undefined, which expands to nothing, in a path too (a path parameter whose schema admits `null`). In the `matrix` style, an empty value has no `=` (`;color`), and the parameter's name is percent-encoded (`;my%20tag=a`).
- A path segment that is empty, `.` or `..` once its parameters are put in would reach another endpoint: `toRawRequest` throws `PathParameterError`, naming the segment's first parameter, before anything is sent. The segment is checked whole: `/files/{name}.json` with an empty `name` sends `/files/.json`.
- Header parameters are sent with lower-case names, their values as text. In 3.2, as given: OpenAPI 3.2 says not to percent-encode headers, and to give a value that needs quoting or escaping quoted or escaped. In 3.0 and 3.1, whose `simple` style is RFC 6570's, each value and key is percent-encoded as a path's is (`a b` is `a%20b`, a comma in an item `%2C`). A header defined by `content` is its text as given, in each version. Cookie parameters are joined in one `cookie` header with `; `: one of the `form` style as RFC 6570 serializes it, percent-encoded, an exploded array's or object's pairs joined with `&` (`trail=x&trail=y`, as OpenAPI's form style does; its Appendix D notes that cookies want `; ` there, which the `cookie` style gives); one of the `cookie` style as RFC 6265 writes cookies, not percent-encoded, an exploded array's or object's pairs each a cookie (`trail=x; trail=y`), so a value that needs escaping is given escaped.
- A parameter defined by `content` is a `String` (the text its media type serializes to, which you pass), sent as any string parameter is; with `application/x-www-form-urlencoded` it is its schema's type, serialized as a form (below).
- The `in: querystring` parameter (3.2) is the whole query after the path's: an object for `application/x-www-form-urlencoded`, serialized as a form; for any other media type the text of the query, already encoded, sent as written.

### Headers and bodies

- `accept` lists the media types of every response of the operation whose content is read (see [Results](#results)), without parameters, in document order, once each; an operation whose responses have none sends no `accept`.
- A body is encoded by its media type:
  - JSON (`application/json`, `+json`, and the ranges `*/*` and `application/*`): the value's JSON, as UTF-8.
  - JSON Lines (`application/jsonl`, `application/x-ndjson`) and JSON text sequences (`application/json-seq`, `+json-seq`): a `Stream` of items (see [Streams](#streams)), each sent as the stream gives it, as its JSON and a line feed (`\n`), after a record separator (U+001E) in a JSON text sequence, in UTF-8. The body is a `bodyStream`, sent chunked.
  - Text (`text/*`, `application/xml`, `+xml`): the string as UTF-8. So is a `text/event-stream` body, which servers send: a request's is text, as written.
  - `application/x-www-form-urlencoded`: each field of the object serialized as a query parameter is, by its `encoding`'s `style` and `explode` (default `form`, exploded), joined with `&`.
  - `multipart/*`: one part per field, in the object's order, with `content-disposition: form-data; name="<field>"`. An array repeats the field. Binary content (`format: binary`, a `BinaryContent`) is a file part (see [Binary content](#binary-content)); a string, number or boolean a text part; any other value its JSON text with `content-type: application/json`; `null` is left out. The field's `encoding` gives its parts their `content-type` where its `contentType` is one media type, not a range or a list (`image/*`, `image/png, image/jpeg`): `encoding: { sdp: { contentType: application/sdp } }` sends the text part `sdp` with `content-type: application/sdp`, in place of a text part's none and a JSON part's `application/json`, and a file part's where its `BinaryContent` names none. In 3.1 and 3.2, a `multipart/form-data` field whose `encoding` states `style`, `explode` or `allowReserved` is serialized as a form's field of that style is, its `contentType` ignored, as OpenAPI says: each of its pairs a text part, not percent-encoded (OpenAPI 3.2 says so; `allowReserved` has no effect): `encoding: { tags: { explode: false } }` sends `tags` as one part `a,b`, `deepObject` sends `meta[k]`, an exploded object a part for each of its fields. Binary content is a file part whatever the style. 3.0, which applies `style` to `application/x-www-form-urlencoded` only, and other multipart types, ignore it. In 3.2, a multipart body that is an array (`multipart/mixed`, `multipart/related`) is its items, one part each, in order, without `content-disposition` (but a file part's `attachment; filename="…"`): binary content a file part, a string, number or boolean a text part, any other value (`null` too, and an array, which is one part) its JSON text with `content-type: application/json`. Each part's `content-type` is the media type its position's entry in `prefixEncoding` names, or past them `itemEncoding`'s, where it is one media type. A `multipart/form-data` body that is an array, whose parts the Encoding Objects' `headers` name, is an error; so is `encoding` beside `prefixEncoding` or `itemEncoding`, as OpenAPI says it must not be present.
  - Any other media type (`application/octet-stream`, `image/png`): the `BinaryContent` as it is. So is a wildcard's (`*/*`) body whose schema is binary.
- A body of several media types is a sealed class with a variant per media type, named after its kind (`ReplaceItemBodyJson(item)`, `ReplaceItemBodyText(text)`; `JsonLines`, `JsonSeq`, `Form`, `Multipart`, `Bytes`); media types of the same kind (JSON, JSON Lines, JSON text sequences, text, form, multipart, bytes), Dart type and `encoding` (as it is read: the style and explode of a form's fields and of a multipart field serialized in its style, the media type of a multipart field's parts) are one body, or one variant.
- `content-type` is the media type the body is sent as, as written, parameters included (`text/plain; charset=utf-8`), a multipart body's with the boundary added (`multipart/form-data; boundary=…`).
- Where the body, or a variant of it, can be sent as more than one media type (one body of several, or a range: `text/*`, `image/*`, `*/*`), the operation takes `contentType`, the one to send: one of its media types, or one a range of them covers (`image/png` for `image/*`), compared without parameters, in any case, and sent as written (a multipart one with the boundary). Left out (`null`), it is the first media type, or for a range: `application/json` for JSON (`*/*`, `application/*`), `application/octet-stream` for bytes under `*/*` or `application/*`, `text/plain` for `text/*`, `multipart/form-data` for `multipart/*`; another range (`image/*`) has none. The body is encoded by the kind of the media type the document gives, whatever `contentType` names.
- `toRawRequest` throws `ArgumentError` before anything is sent where `contentType` is none of the media types of the body (of its variant), is itself a range, or is left out where the range names none. Without a body, `contentType` is not read.
- An optional body left out (`null`) sends no body and no `content-type`; one whose schema admits no value (`Never`, so the body is `Null`) is always left out. A required parameter or body that admits no value is `Never`: no call makes that operation (or a webhook or callback request with it), and `operations.igata.dart` then ignores `dead_code` and `receiver_of_type_never`, which the code that would read it has. A request body on GET or HEAD is left out (a browser cannot send one, and OpenAPI 3.0 has consumers ignore it), with a warning where it is required. One on any other method is kept, on DELETE in 3.0 too, although OpenAPI 3.0 has consumers ignore a body where HTTP/1.1 leaves its meaning open: clients send it, 3.1 permits it, and APIs require one (GitHub's, in its 3.0 description as in its 3.1 one), whose calls could not be made without it.

### Binary content

The bytes a request sends, a binary body or a multipart part (see [types](types.md#media-types)), are a `BinaryContent`:

```dart
BinaryContent(bytes, filename: 'cat.png', contentType: 'image/png');
BinaryContent.stream(file.openRead(), length: file.lengthSync(), filename: 'talk.mp3');
```

- `BinaryContent(bytes, {filename, contentType})` sends `bytes`, a `Uint8List`. `BinaryContent.stream(stream, {length, filename, contentType})` sends what `stream`, a `Stream<List<int>>`, gives while the request is sent, without holding it all in memory; `length` is the number of bytes it gives, where known. `bytes`, `stream`, `length` (the bytes' length, or the stream's as given), `filename` and `contentType` read them back.
- As a body it is sent as it is: its bytes as the request's `body`, or its stream as `bodyStream` (with `content-length` where its length is known). The media type of a body is the operation's (`contentType`, above); `filename` and `contentType` are a multipart part's.
- As a multipart part it is a file part: `filename="<its filename>"`, or `blob` where it has none (as a browser's `FormData` names a `Blob`), with `content-type:` its `contentType`, or else the media type the field's `encoding` names, or else `application/octet-stream`. A part that is a stream makes the multipart body a stream (`bodyStream`), whose length is known where every part's is.
- Two are equal where they have the same bytes (by content) or the same stream (the same object), and the same `length`, `filename` and `contentType`. `toString` is `BinaryContent(1024 bytes, cat.png, image/png)` (`? bytes` for a stream of unknown length).

## Results

`decodeResponse` returns the operation's sealed result, one variant per status the document lists:

| Status | Variant |
| --- | --- |
| a code (`200`, `404`) | `GetPetResult200`, `GetPetResult404` |
| a range (`2XX`, `4XX`) | `GetPetResult2XX`, `GetPetResult4XX` |
| `default` | `GetPetResultDefault` |
| none of them, without `default`; a 204, 205 or 304 that a range or `default` with content would take | `GetPetResultUnexpected` |

- A response's status picks the variant of its code, or else of its range, or else `default`, or else `Unexpected`.
- HTTP sends a response to HEAD, and a 204, 205 or 304, without content (RFC 9110). So a HEAD operation's variants, and the variants of the codes 204, 205 and 304, have no `data`, whatever `content` the document gives them, which is not read. A 204, 205 or 304 the document does not list by its code, which a range or `default` with content would take, is `Unexpected`: it cannot carry that content.
- The variants of a 2xx status the document lists by its code or as `2XX` extend the result; every other variant, those of the other codes and ranges, `default` and `Unexpected`, extends the sealed class `GetPetResultOther` (`<Result>Other`), which extends the result and implements the runtime's `ApiOtherResult` (`status`, `response`), the same for every operation: `result is! ApiOtherResult` is whether `dataOrThrow` returns, where the operation is not known (in `withSend`). There is always one, as there is always `default` or `Unexpected`. A `default` or `Unexpected` of a 2xx status is one of the others: the others are the results `dataOrThrow` throws for, not the error statuses.
- Every variant has `status` and `response` (the `RawResponse`, with its headers). Whether it is a documented 2xx is whether it is not one of the others (`is! GetPetResultOther`, `is! ApiOtherResult`). A variant whose status has content has `data`, of the content's type, and one whose response lists headers a getter for each (see [Response headers](#response-headers)).
- `dataOrThrow` returns the `data` of a documented 2xx status (`null` for one without content), and throws `ApiStatusException<GetPetResultOther>` for any other result, `default`'s and an undocumented 2xx too (`default` describes errors, mostly). Its type is the data's type where they agree; nullable where some of those statuses have no content; `void` where none has; `Object?` where they differ; `Never` where the document lists no 2xx status, since it always throws.
- `dataOrNull` returns the same `data`, and `null` for any other result. Where `dataOrThrow` is `void`, `Never` or `Null` (or a typedef of `Never` or `Null`), the result has no `dataOrNull`, which would say nothing: calling it does not compile. Where the data itself can be `null` (`Pet?`, a 2xx without content beside one with), a `null` does not tell a 2xx from the others: use `dataOrThrow` or a `switch` there.
- Every result implements `ApiResult<T>` (`status`, `response`, `dataOrThrow`), `T` the type of `dataOrThrow`, and one with `dataOrNull` implements `ApiDataResult<T>`. On the `Future` of a result, `dataOrThrow` and `dataOrNull` are those of the result to come: `await api.getPet(id: 1).dataOrThrow`.
- A `switch` over the result is checked for exhaustiveness; the variant's doc comment is the response's description. A case of the others ends it without naming each, and stops compiling when the document gains a 2xx status:

```dart
switch (await api.getPet(id: 1)) {
  case GetPetResult200(:final data):
    show(data);
  case GetPetResult404():
    showNotFound();
  case final GetPetResultOther other:
    showError(other.status);
}

try {
  show(await api.getPet(id: 1).dataOrThrow);
} on ApiStatusException<GetPetResultOther> catch (e) {
  switch (e.result) {
    case GetPetResult404():
      showNotFound();
    case GetPetResultUnexpected():
      showError(e.statusCode);
  }
}
```

- HTTP error statuses do not throw: they are variants.

### Response bodies

- A status with one media type reads the body as that type, whatever the response's `content-type`. With several, it reads it as the first one the `content-type` matches (the media type without parameters, in any case, or a range that holds it: `image/*`, `*/*`), or as the first one where none does or there is no `content-type`. `data` has the type the media types share, or `Object?` where they differ (with a note).
- JSON is decoded from UTF-8 (an empty body is `null`) into the schema's type (see [types](types.md#decoding)). Text, and a form or multipart response, are a `String` (malformed UTF-8 replaced). JSON Lines, JSON text sequences and `text/event-stream` are a `Stream` of their items (see [Streams](#streams)). Any other media type is the `Uint8List`.

### Streams

The content of a sequential media type, as OpenAPI 3.2 calls them, is a `Stream` of its items, read as they arrive:

| Media type | An item | Without `itemSchema` |
| --- | --- | --- |
| JSON Lines: `application/jsonl`, `application/x-ndjson` | a JSON value per line (up to `\n`); a line of white space is none | `Object?` |
| JSON text sequences: `application/json-seq`, `+json-seq` | a JSON value after each record separator (U+001E), up to the next; white space alone is none | `Object?` |
| `text/event-stream` | an event | `ServerSentEvent` |

```dart
final result = await api.watchEvents();
if (result case WatchEventsResult200(:final data)) {
  await for (final event in data) {
    print('${event.event}: ${event.data}');
  }
}
```

- `data` is `Stream<T>`, where `T` is the type of the media type's `itemSchema` (3.2), or else the one above (see [types](types.md#media-types)). A JSON sequence's items are read from UTF-8 as JSON into `T`; an event with an `itemSchema` is read into `T` from the object OpenAPI makes of it, its `toJson()`.
- A `text/event-stream` is read as the HTML standard reads one: as UTF-8 (malformed bytes replaced, a leading byte order mark dropped), in lines that end at `\r\n`, `\n` or `\r`. A line that starts with `:` is a comment; any other is a field, its name before the first `:` and its value after it, without one space that follows the `:` (a line without `:` is a name with an empty value); an empty line ends an event. Fields other than `data`, `event`, `id` and `retry` are ignored. An event is one where it has `data`; one the body ends before its empty line is not.
- `ServerSentEvent(data, {event, id, retry})` has `data` (the values of its `data` lines joined with `\n`), `event` (the value of its last `event` line, `null` where it has none or that is empty: the type `message`), `id` (the last event ID: the value of the last `id` line, in this event or one before it, `null` where there is none or it is empty; a value with U+0000 is ignored) and `retry` (the value of its last `retry` line of digits only, as an `int`, the reconnection time in milliseconds; a value too large for an `int` is ignored). `toJson()` is `{"data": …}` with `event`, `id` and `retry` where they are not `null`; `==` compares the four, and `toString` is `ServerSentEvent({"data":"hi","event":"ping"})`.
- The stream gives each item once its end has arrived, and ends with the body. A value its type does not admit (`$[2].id: expected a string, got a number`, the item counted from 0), a JSON sequence's item that is not JSON (`$[2]: not valid JSON`), or a JSON sequence that is not UTF-8 (`body is not UTF-8`) ends it with a `ResponseBodyException`, after the items before it. An error of the body itself (a lost connection) ends it as it is.
- The body is read once, when the stream is listened to. A stream that is not listened to, or whose subscription is not cancelled, keeps the response open.
- An operation with such a response sends its request with `streamResponse: true`, which asks the `HttpFetch` for the body as it arrives (`RawResponse.bodyStream`). `readsStream(response)` says whether `decodeResponse` reads a response as a stream, by its status and content-type, as `decodeResponse` picks the media type; where it does not (a JSON error), `send`, of a client or a fake, reads the `bodyStream` whole first. A response whose body is in `body` gives a stream of the items in it.

### Response headers

- A variant whose response lists `headers` has a getter for each (but `Content-Type`, which OpenAPI says to ignore), named as a member is from the header's name (`X-RateLimit-Limit` is `xRateLimitLimit`, see [types](types.md#names)), of its schema's type. A header defined by `content` has its media type's schema's type where that is JSON (`Object?` without a schema), read from the text as JSON, and is a `String` for any other media type.
- A getter reads the header when it is called, from `response.header(name)` (its values joined with `, `): `null` where the response does not have it, unless its `required` is `true`: then its type is not nullable, and a response without it throws `ResponseHeaderException`.
- The text is read in the `simple` style, the only one OpenAPI gives headers: a string is the text; a number or boolean is the JSON value it writes; an array is its parts between commas (`1,2`, `1, 2`); an object is its keys and values between commas (`R,100,G,200`), or its `key=value` parts where `explode` is `true` (`R=100,G=200`), each value read by its property's type; an array or object inside one of them is its JSON text (`[1,2],[3]`), as the request side writes it. A comma inside the JSON text of an array or object does not split the text, each part is trimmed, and an empty text is an empty array or object. The value of a union, of an enum of values of several types, and of `Object?` is the text. In 3.0 and 3.1, which percent-encode it (see [Parameters](#parameters)), each part, key and value is percent-decoded once the text is split (`+` is a plus sign), and a text that is not percent-encoded throws (`$: not percent-encoded`); in 3.2 the text is read as it is.
- A text its type does not admit throws `ResponseHeaderException`, which has `response`, `header` (the name) and `message` (`$: expected an integer, got a string`).

## Servers

`ApiServers` (`<Name>Servers`) has a static function per entry of the document's top-level `servers`, in order: `server1()`, `server2()`, …, documented with the server's description. A document without `servers`, or with `servers: []`, is served at `/`, as OpenAPI says: its `server1()` returns `/`.

- Each variable is a named argument of type `String`, by its name in lowerCamelCase (`base-path` is `basePath`), whose default is the variable's `default`, which OpenAPI requires: a variable without one, or whose default is not a string, is an error.
- A name in braces in the URL (`{region}`) that `variables` does not have, which OpenAPI does not require it to, is a `required String` argument without a default, after the variables, in the order the URL first names them: its value is yours to give.
- Where a variable has an `enum`, the strings it lists are its values, and any other throws `ArgumentError`.
- The function returns the URL with the values put in, as a `Uri`. A relative URL (`/v2`) is returned as it is: it resolves against where the document is served, which only you know.

An operation whose `servers` are not empty, or else whose path item's are not, is not served by the document's servers: its own replace its path item's, and an empty `servers: []` is read as absent.

- Its class takes `required Uri server`, where it is sent, in place of the client's base URL (which `withOrigin` and `withBaseUrl` do not change): `api.uploadAsset(server: UploadAssetServers.server1(), …)`.
- `UploadAssetServers` (`<Operation>Servers`) has a static function per server of the operation, as `ApiServers` has for the document's, with the same rules. They are where the document says it is served, not the only URLs that serve it, so `server` takes any `Uri`: another deployment's (GitHub Enterprise Server), a proxy's, a mock's, or the origin of a URL an earlier response gave (`upload_url`).
- The URL is built as with a base URL (see [URL](#url)), and `canonicalKey` leaves the server out as it leaves the base URL out.

## Exceptions

| Thrown | When |
| --- | --- |
| `ApiStatusException<R extends ApiOtherResult>` | `dataOrThrow` on a result without the data asked for, `R` the operation's others (`GetPetResultOther`); has `result` (the variant; an `ApiOtherResult` where `R` is not named, `on ApiStatusException catch (e)`), `response` (the result's) and `statusCode`; its `toString` is `ApiStatusException: status 404` |
| `ResponseBodyException` | a body that is not UTF-8 (`body is not UTF-8`) or not JSON (`body is not valid JSON`) where JSON is documented, or a JSON value the type does not admit (`$.items[1].id: expected an integer, got a string`, see [types](types.md#decoding)); for a stream, the error that ends it (see [Streams](#streams)); has `response`, `message` and `cause`; its `toString` is `ResponseBodyException (status 200): body is not valid JSON` |
| `ResponseHeaderException` | a header getter on a response without the header its document requires (`missing`), or whose text its type does not admit (`$: expected an integer, got a string`, `$: expected keys and values`, `$: expected key=value pairs`, `$: not JSON`, see [Response headers](#response-headers)); has `response`, `header`, `message` and `cause`; its `toString` is `ResponseHeaderException (status 200, X-Rate-Limit): $: expected an integer, got a string` |
| `PathParameterError` | a path segment that is empty, `.` or `..` once its parameters are put in; an `ArgumentError` with `parameter` (the name of the segment's first parameter) and its value, thrown before `fetch` is called |
| `ArgumentError` | a `contentType` the body cannot be sent as (see [Headers and bodies](#headers-and-bodies)), thrown before `fetch` is called; a webhook's or callback's response whose `statusCode` is not of its range, or whose `contentType` its body cannot be sent as, from `toRawResponse` |
| `RequestParameterException` | `fromRawRequest` of a webhook's or callback's request without a parameter its document requires (`missing`), or with a text its type does not admit (`$: expected an integer, got a string`, `$: not percent-encoded`; see [Webhooks and callbacks](#webhooks-and-callbacks)); has `request`, `location` (`query`, `querystring`, `header` or `cookie`), `name`, `message` and `cause`; its `toString` is `RequestParameterException (header X-Signature): missing` |
| `RequestBodyException` | `fromRawRequest` of a request whose body cannot be read as its media type: not UTF-8 (`body is not UTF-8`) or not JSON (`body is not valid JSON`) where JSON is documented, a multipart body without a boundary or of no parts (`body is not multipart`), a value its type does not admit (`$.id: expected an integer, got a string`); for a stream, the error that ends it; has `request`, `message` and `cause`; its `toString` is `RequestBodyException (POST /hooks/pets): body is not valid JSON` |

An exception the `HttpFetch` throws (a network failure, a timeout) reaches the caller as it is.

## Tests

```dart
import 'dart:convert';

final fake = ApiClient.fake(
  (operation) => switch (operation) {
    GetPetOperation(:final id) => RawResponse(
      statusCode: 200,
      body: utf8.encode('{"id": $id, "name": "Tama"}'),
    ),
    PutPetOperation() => PutPetResult204(RawResponse(statusCode: 204)),
  },
);
```

- `ApiClient.fake(handler)` answers operations without HTTP, and is an `ApiClient`: pass it where the code under test takes one. Its `withHeaders`, `withContext`, `withFetch`, `withOrigin` and `withBaseUrl` return it as it is; its `withSend` wraps it, so a retry or cache of `withSend` is tested against it. The handler receives the operation as the document's sealed type, so its `switch` is checked for exhaustiveness and stops compiling when the document gains an operation. It returns (or completes with) a `RawResponse`, which the operation decodes as a real one, or the operation's result itself; anything else is a `StateError`. A stream's response may have its body in `body` (`utf8.encode('data: hi\n\n')`) or in `bodyStream`.
- To check the requests themselves, give an `ApiClient` an `HttpFetch` that records them, or call `toRawRequest(baseUrl)`.

## Webhooks and callbacks

```dart
Future<RawResponse> receive(RawRequest request) async {
  final hook = PetAddedWebhook.fromRawRequest(request);
  await store(hook.body);
  return const PetAddedWebhookResponse200().toRawResponse();
}
```

A webhook or callback is a request the API sends to a receiver you implement, and the response the receiver sends back (see [types](types.md#webhooks-and-callbacks)). So its classes go the other way round: the request is read from a `RawRequest`, and the response is written as a `RawResponse`, each as an igata client writes and reads them. Your HTTP server turns its request into a `RawRequest` (the method; the URL with its query as sent; the headers by lower-case name, those sent several times with their values joined by `, `; the body's bytes in `body`) and the `RawResponse` into its response; `ApiClient` takes no part. For each operation of `webhooks` and `callbacks`, `operations.igata.dart` has, a callback's after its operation's result (and servers), a webhook's after the extension:

- **A class of the request**, `PetAddedWebhook` (a callback's `PostSubscribeEventCallback`), with a `const` constructor whose named arguments are its parameters and its body (`body`), the required ones `required`; `==` and `hashCode` by its fields, as an operation's, and `toString` (`PetAddedWebhook(POST pet-added)`).
- `PetAddedWebhook.fromRawRequest(request)`, which reads the request as a client sends it (see [Requests](#requests)):
  - A query parameter from the query of `request.url`, by its style and explode: a string, number or boolean from its value (the first, where it is repeated; empty where the key has no `=`); an array from its values where exploded, or else from its value split at the style's delimiter (`,`, or with `spaceDelimited` and `pipeDelimited` a space and `|` once the value is decoded); an object from its keys and values (`R,100,G,200`), or where exploded from keys of their own (every key of the query that is no parameter's name, nor a `name[…]` key of one), or with `deepObject` from its `name[key]` keys (`name[key][key]` for an object in it, a key repeated for an array). Each part is percent-decoded (`+` a space, malformed UTF-8 replaced) once it is split; a text that is not percent-encoded (a `%` without two hex digits, a character that is not ASCII) is an error (`$: not percent-encoded`). A number or boolean is the JSON value its text writes, or else the text, which its type rejects; an array or object inside an array or object is its JSON text, but where `deepObject` nests it. A union whose every member is an object (a class or a map) is read as an object: each key as the members that declare it read it, or, where none does, as the members read their other values (as text, where one does not say what they are); where they read it differently, as its text. Any other union's value, and `Object?`'s, are the text.
  - A header from its text in the `simple` style, as a response header is read (see [Response headers](#response-headers)), and a cookie from the `cookie` header's `name=value` pairs, as a query parameter is: of the `form` style, the pairs of each cookie split at `&` too, its values percent-decoded (`+` as it is); of the `cookie` style, each cookie one pair, its value as it is sent.
  - A parameter defined by `content` is its text (decoded, for a query or cookie), but with `application/x-www-form-urlencoded`: its text is a form, read as a form body is (below). The `in: querystring` parameter (3.2) is the URL's query as sent, still percent-encoded, or for a form the object the whole query is, read as a form body is.
  - The body from `body`, by the media type the request's `content-type` matches, or else the first, as a response's is chosen (see [Response bodies](#response-bodies)): JSON from UTF-8 (an empty body is `null`); text from UTF-8, malformed bytes replaced; bytes as they are. JSON Lines and JSON text sequences are a `Stream` of items (see [Streams](#streams)) from `bodyStream`, or else `body`. An optional body is `null` where the request has none (no `bodyStream`, and `body` empty or `null`).
  - A form body's object from its `name=value` pairs (UTF-8): each property by its `encoding` as a query parameter is, an exploded object's keys being those that are no property's name, nor a `name[…]` key of one; each other key, where no property is an exploded object (which has them), as its text, a list where the key is repeated, read by the type of the object's other values (`additionalProperties`) as a parameter's value is. A form body of a map, or without a schema, has each key so, read by the map's value type. One of a union whose every member is an object is read as an object of properties is, its properties the keys its members declare, but one they declare as different kinds of value (a value, an array, an object), each read as such a union's object's (above). One of any other union has each key as its text.
  - A multipart body's object from its parts, split at the boundary its `content-type` names, each property from the parts of its name: binary content from its part as `BinaryContent` (its bytes, the part's `filename` and `content-type`); an array (one of `prefixItems` too) from a part for each item, each read as a property of the item's type is; a union's value and `Object?`'s as `BinaryContent` where the part has a `filename`, as the JSON its text is where its `content-type` is JSON, or else as its text, a list where there are several parts; any other value from its first part: a string its text (UTF-8, malformed bytes replaced), a number or boolean the JSON its text writes, an object its JSON text (and an array, where it is an item). Each other field is read by the type of the object's other values, as a property is. A body that is an array (3.2, above) is read from its parts by position, each as an array's item is, named or not. A field serialized in its style (3.1 and 3.2, above) is read from its parts' texts as a form's field of that style is, and an exploded object of one takes the parts no property is named as. A multipart body of a map (or without a schema) has each field read by the map's value type (as a union's value is, without a schema); one of a union whose every member is an object has each field read as the members that declare it read it, or, where none does, as the members read their other values (as a union's value is, where one does not say what they are), and where they read it differently as a union's value is; one of any other union has each field as a union's value is. A body of no parts is an object of no fields.
  - A required parameter the request does not have, or a text its type does not admit, throws `RequestParameterException`. A body it cannot read as its media type (`body is not valid JSON`, `body is not UTF-8`, `body is not multipart`: no `boundary` in its `content-type`, no closing delimiter, or a part without a header block or a `name`), or a value its type does not admit, throws `RequestBodyException`, and so does an item of a stream, which ends it.
- **A sealed class of the responses**, `PetAddedWebhookResponse`, with `statusCode` and `toRawResponse()`, and a variant for each status the document lists: `PetAddedWebhookResponse200`, `PetAddedWebhookResponse4XX`, `PetAddedWebhookResponseDefault`. Its `const` constructor takes the status code first for a range or `default`, and its named arguments are its body (`body`, required) where the status has content, `contentType` where that can be sent as more than one media type, as an operation's, and its headers, named as members (see [types](types.md#names)), the required ones `required`. `==` and `hashCode` are by its status and fields, and `toString` is `PetAddedWebhookResponse200(200)`.
- `toRawResponse()` writes the response as an operation writes a request (see [Headers and bodies](#headers-and-bodies)): the status; each header that is not `null` by its lower-case name, in the `simple` style as a header parameter is sent (percent-encoded in 3.0 and 3.1; a header defined by a JSON `content` as its JSON text, by any other `content` as the string); and the body encoded by its media type, with its `content-type`, a stream (binary content of a stream, a multipart body with a part of one, a JSON sequence) as `bodyStream`. It throws `ArgumentError` where the status code is not of the range (`2XX`) of its variant, and where `contentType` names a media type the body cannot be sent as.

## Owning the runtime

`igata init` writes `client.dart` into your project, and `generate` writes it into the output directory where there is none; neither overwrites it but `init --force`, and `check` does not compare it. It is yours: edit it as you like. Its first line, and an adapter's, names the igata that wrote it, `// Written by igata 0.1.0. This file is yours to edit.` (`// Written by igata. This file is yours to edit.` with `--omit-version`), as the generated files' first line is `// Generated by igata 0.1.0. Do not edit.`. The generated operations refer to the constant `igataRuntimeVersion1`, so generated code and a runtime of incompatible versions do not compile together. After upgrading igata, run `igata init --force` (with the same `-o`) and reapply your edits.
