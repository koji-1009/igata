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

The generated operations run on the runtime, `client.dart`: one file that imports only `dart:async`, `dart:convert`, `dart:math` and `dart:typed_data`, so it runs on the VM, in Flutter and on the web. It declares:

- what the operations are written against: `IgataOperation`, `IgataQueryOperation`, `IgataMutationOperation`, `IgataHttpFetch`, `IgataRawRequest`, `IgataRawResponse`, `IgataBinaryContent` (the bytes they send), `IgataMultipartPart` (a part of a multipart body), `IgataPartHeader` (a header of its parts) and `IgataServerSentEvent` (an event they read);
- the client that sends them: `IgataClient`, which the generated code names `ApiClient` for its document, and `IgataSend`, its send;
- what every result is: `IgataResult`, `IgataDataResult`, `IgataOtherResult`;
- the exceptions;
- the functions the generated code calls to build requests and read responses: `joinApiUri` and those named `igata…`.

[Recipes](recipes.md) shows authentication, timeouts, cancellation, retries and caching with each adapter. [Requests](#requests) and [Responses](#responses), at the end, say what an operation sends and how it reads what comes back.

## `IgataHttpFetch`

```dart
typedef IgataHttpFetch = Future<IgataRawResponse> Function(IgataRawRequest request);
```

Every request goes through one function, which sends an `IgataRawRequest` and returns the `IgataRawResponse`; any HTTP library can provide it.

- `IgataRawRequest` has:
  - `method`, as the document writes it (`GET`, `COPY`);
  - `url`, a `Uri`: absolute, or only the path and query when the client has no base URL;
  - `headers`, with lower-case names;
  - `body`, a `Uint8List`, or `null` for none;
  - `bodyStream`, a `Stream<List<int>>` sent in place of `body`: a body of an `IgataBinaryContent.stream`, or a multipart body with a part of one, its length in `content-length` where it is known (see [Binary content](#binary-content));
  - `streamResponse`: `true` asks for the response's body as a stream (see [Streams](#streams));
  - `context`: any value the client passes to the `IgataHttpFetch` with the request (see [`withContext`](#apiclient)), such as a dio `CancelToken`, a timeout or a trace ID; the runtime does not read it;
  - `copyWith`, a copy with the values given. One left out is kept, and a `body`, `bodyStream` or `context` of `null` is none: `copyWith(body: bytes, bodyStream: null)` sends the bytes a wrapper read from the stream.

  It is a plain value, so a wrapper may change it or send it again, but not one with a `bodyStream`, which can be read once. Its `toString` is `IgataRawRequest(GET https://api.example.com/pets/1)`.
- `IgataRawResponse` has:
  - `statusCode`;
  - `headers`, by lower-case name, a list of values each, since a header may be sent several times;
  - `body`, a `Uint8List`, empty when there is none;
  - `bodyStream`, a `Stream<List<int>>` of the body as it arrives, in place of `body`, where the request asked for it with `streamResponse`; it can be read once.

  `header(name)` joins a header's values with `, `, but `set-cookie`'s, which hold commas, with `\n`. `contentType` is `header('content-type')`. Its `toString` is `IgataRawResponse(200, 12 bytes)`, or `IgataRawResponse(200, stream)`.

Authentication, retries, logging and timeouts are a wrapper around it:

```dart
IgataHttpFetch withToken(IgataHttpFetch fetch, Future<String> Function() token) =>
    (request) async => fetch(
      request.copyWith(
        headers: {'authorization': 'Bearer ${await token()}', ...request.headers},
      ),
    );
```

The wrapper puts its header before the request's, so that a request that already has one keeps it. The headers of [`withHeaders`](#apiclient) are in the request before the `IgataHttpFetch` is called, so `api.withHeaders({'authorization': 'Bearer other'})` sends that one.

## Adapters

`igata init -a <adapter>` writes an `IgataHttpFetch` over an HTTP library next to the runtime. It is yours, as the runtime is (see [Owning the runtime](#owning-the-runtime)).

| Adapter | File | Function | Notes |
| --- | --- | --- | --- |
| `dart_io` | `io_fetch.dart` | `ioFetch(HttpClient client)` | needs an absolute URL: give the `ApiClient` a `baseUrl` |
| `http` | `http_fetch.dart` | `httpFetch(http.Client client)` | needs `http` 1.2.0 or later, and an absolute URL; `package:http` joins the values of a header sent several times into one, but `set-cookie`'s |
| `dio` | `dio_fetch.dart` | `dioFetch(Dio dio)` | needs `dio`; see below |

- With dio, an `ApiClient` without `baseUrl` sends relative URLs, which dio puts under its own `BaseOptions.baseUrl`. Every status is returned as a response (`validateStatus: (_) => true`), and the body is read as bytes. A `CancelToken` as the request's `context` (`api.withContext(token)`) cancels the request, and any other context is none.
- Each adapter sends a `bodyStream` as it arrives (dart:io `addStream`, `http.StreamedRequest`, dio's `Stream` data), with the `content-length` the request has, or else chunked.
- Where the request has `streamResponse`, each returns the body as it arrives, as `bodyStream` (dart:io's `HttpClientResponse`, `http.StreamedResponse`'s `stream`, dio's `ResponseType.stream`), and closes the response where its subscription is cancelled.

An adapter for another library is a function of that shape: send `request.method` to `request.url` with `request.headers` and `request.body` or `request.bodyStream`, and return the status, headers and body bytes. Where `request.streamResponse` is `true`, return the body as `bodyStream`, a stream that closes the response where its subscription is cancelled; an adapter that returns the bytes there works too, but gives a stream only once the body has ended.

## `ApiClient`

```dart
typedef ApiClient = IgataClient<ApiSchema>; // in operations.igata.dart

const factory IgataClient({Uri? baseUrl, required IgataHttpFetch fetch});
const factory IgataClient.fake(FutureOr<Object?> Function(TSchema operation) handler);
```

`operations.igata.dart` names the runtime's `IgataClient` for its document: `ApiClient` (`<Name>Client`, `Api` being the `--name` option) is `IgataClient<ApiSchema>`. So `ApiClient(…)` and `ApiClient.fake(…)` make one, and a class that sends the API's operations takes an `ApiClient` whether it is real or fake. The operations are methods of it (see [Operations](#operations)).

- `ApiClient(baseUrl: …, fetch: …)` sends through `fetch`. `send(operation)`:
  1. builds the operation's request with the base URL (`toRawRequest`);
  2. adds the client's headers and context (below);
  3. passes it to `fetch`;
  4. reads a `bodyStream` whole where the operation does not read the response as a stream (`readsStream`);
  5. returns the result the operation reads from the response (`decodeResponse`).
- `ApiClient.fake(handler)` answers without HTTP (see [Tests](#tests)).
- `baseUrl` is where the operations' paths go (see [URL](#url)), but for an operation with servers of its own, which names its `server` (see [Servers](#servers)). `null` sends relative URLs, for an `IgataHttpFetch` that resolves them (dio with its own base URL). A fake's is `null`.
- `ApiClient` sends only the operations of its document. Each document's operations extend one sealed class, `ApiOperationBase`, and `ApiSchema` is `ApiOperationBase<Object?>`. So another document's operation does not compile, nor does a client of another document (`AuthClient`, of `--name Auth`) stand in for it. Documents generated with a shared runtime (`--client`) share `IgataClient`.

Each `with` method returns a client that sends otherwise. Each keeps what the others set, so they chain in any order, for one request (`api.withHeaders({…}).getPet(id: 1)`) or for a client to keep:

| Method | The client returned |
| --- | --- |
| `withFetch((next) => …)` | sends through the `IgataHttpFetch` the function makes of the client's own, `next` (authentication, logging, a retry of some requests) |
| `withHeaders(headers)` | sends `headers` with each request (names in any case, sent in lower case), over the operation's own of the same name (`accept`) |
| `withContext(context)` | passes `context` to its `IgataHttpFetch` as each request's `IgataRawRequest.context`, in place of an earlier `withContext`'s; `withContext(null)` passes none |
| `withSend((next) => …)` | sends each operation through the send the function makes of the client's own, `next` (a retry of the `IgataQueryOperation`s only, a cache keyed by the operation) |

- The headers of an earlier `withHeaders` stay, but where later ones name them. The headers and context are added to the request once, as it is sent: `withHeaders({'x-trace': '1'}).withHeaders({'x-trace': '2'})` sends `2`. An `IgataHttpFetch` of `withFetch` sees the request with them.
- The `next` of `withSend` is an `IgataSend<ApiSchema>`, `Future<R> Function<R>(IgataOperation<ApiSchema, R> operation)`. The other `with` methods keep it, and a later `withSend` wraps an earlier one.
- Dart has no generic function literal, so the function of `withSend` returns a local function, generic as `IgataSend<ApiSchema>` is (see [Recipes](recipes.md#4-retrying-queries-not-mutations)).

## Operations

For each operation the document declares under `paths`, `operations.igata.dart` has:

- **A class**, `GetPetOperation`, named after the operation (see [typing rules](type-rules.md#names)).
  - Its `const` constructor takes these named arguments, the required ones `required`: `server`, where the operation has servers of its own (see [Servers](#servers)); its parameters; its body (`body`); and `contentType`, where the body can be sent as more than one media type (see [Headers and bodies](#headers-and-bodies)).
  - It extends `ApiOperationBase<GetPetResult>`. It implements `IgataQueryOperation` for the safe methods (`GET`, `HEAD`, `OPTIONS`, `TRACE`, `QUERY`) or `IgataMutationOperation` for the others, which a client wrapper can tell apart (to cache or retry only queries).
  - It has `method`, `pathSegments` (each percent-encoded), and `queryParametersAll` (the query's names and decoded values, in the order they are sent).
  - It has `toRawRequest(baseUrl)`, `decodeResponse(response)` and `readsStream(response)` (whether `decodeResponse` reads the response's body as a stream, see [Streams](#streams)), which `send` calls. An operation with `server` sends to it, whatever `baseUrl` is.
  - Its `==` and `hashCode` are by its fields: lists and maps by their content, `IgataBinaryContent` as [Binary content](#binary-content) says, a `Stream` as the same object. So a cache or deduplication in memory keys by the operation (a Riverpod family's argument).
  - Its `toString`, for logs, is its class, method, path and query, without the host or the base URL's path (`GetPetOperation(GET /pets/1?include=owner)`). It leaves out the headers, the cookies, the body and the server, so operations that send different requests can print alike.
- **A method of the extension `ApiOperations` on `ApiClient`**, named after the operation in lowerCamelCase, with the same named arguments: `api.getPet(id: 1)` is `api.send(GetPetOperation(id: 1))`.
- **A sealed result**, `GetPetResult` (see [Results](#results)).
- Where the operation has servers of its own, **their functions**, `UploadAssetServers` (see [Servers](#servers)).

A method of `additionalOperations` (3.2) is an operation too, sent with the method as the document writes it (`COPY`). One that is a field of the Path Item (`POST`, `query`) is an error there, as OpenAPI says it must not be. The operations of `webhooks` and `callbacks`, which the API sends, are not read.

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
- An operation that lists no response has `Unexpected` alone. `generate` warns of it where OpenAPI does not allow that: without `responses` in 3.0, and with `responses` that list none in any version.
- The variants of a 2xx status the document lists by its code or as `2XX` extend the result.
- Every other variant (those of the other codes and ranges, `default` and `Unexpected`) extends the sealed class `GetPetResultOther` (`<Result>Other`). There is always one, as there is always `default` or `Unexpected`.
  - `GetPetResultOther` extends the result and implements the runtime's `IgataOtherResult` (`status`, `response`), the same for every operation. So where the operation is not known (in `withSend`), `result is! IgataOtherResult` is whether `dataOrThrow` returns.
  - A `default` or `Unexpected` of a 2xx status is one of the others: the others are the results `dataOrThrow` throws for, not the error statuses.
- Every variant has `status` and `response` (the `IgataRawResponse`, with its headers). Whether it is a documented 2xx is whether it is not one of the others (`is! GetPetResultOther`, `is! IgataOtherResult`). A variant whose status has content has `data`, of the content's type, and one whose response lists headers a getter for each (see [Response headers](#response-headers)).
- `dataOrThrow` returns the `data` of a documented 2xx status (`null` for one without content). It throws `IgataStatusException<GetPetResultOther>` for any other result, `default`'s and an undocumented 2xx too (`default` describes errors, mostly). Its type is:
  - the data's type, where they agree;
  - nullable, where some of those statuses have no content;
  - `void`, where none has;
  - `Object?`, where they differ;
  - `Never`, where the document lists no 2xx status, since it always throws.
- `dataOrNull` returns the same `data`, and `null` for any other result.
  - Where `dataOrThrow` is `void`, `Never` or `Null` (or a typedef of `Never` or `Null`), the result has no `dataOrNull`, which would say nothing: calling it does not compile.
  - Where the data itself can be `null` (`Pet?`, a 2xx without content beside one with), a `null` does not tell a 2xx from the others: use `dataOrThrow` or a `switch` there.
- Every result implements `IgataResult<T>` (`status`, `response`, `dataOrThrow`), `T` the type of `dataOrThrow`, and one with `dataOrNull` implements `IgataDataResult<T>`. On the `Future` of a result, `dataOrThrow` and `dataOrNull` are those of the result to come: `await api.getPet(id: 1).dataOrThrow`.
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
} on IgataStatusException<GetPetResultOther> catch (e) {
  switch (e.result) {
    case GetPetResult404():
      showNotFound();
    case GetPetResultUnexpected():
      showError(e.statusCode);
  }
}
```

- `when` calls the function of the result's variant and returns what it returns, without naming the variants' types. Its result is the type parameter `IgataTResult`.
  - It takes one required function per variant, in the order of the variants: `on` and the status (`on200`, `on2XX` for `2XX` or `2xx`, `onDefault`), and `onUnexpected`. A status the document gains is a function more, so a call without it stops compiling.
  - The function of a code (`on200`) takes the variant's `data` where it has data, and nothing where it has none. The function of a range, of `default` and of `Unexpected`, whose status is not one code, takes the status first: `on4XX: (status, text) => …`, `onUnexpected: (status) => …`.
- `maybeWhen` takes the same functions, each of them optional, and a required `orElse`: it calls the function of the result's variant where it is given, and else `orElse` with the result. It handles some statuses and the rest alike; a status the document gains goes to `orElse`, so a call does not stop compiling.
- On the `Future` of a result, `when` and `maybeWhen` are those of the result to come, by an extension the operation has (`GetPetResultFuture`): `await api.getPet(id: 1).when(…)`.

```dart
final text = await api.getPet(id: 1).when(
  on200: (pet) => pet.name,
  on404: (problem) => problem.title,
  onUnexpected: (status) => 'status $status',
);

final name = await api.getPet(id: 1).maybeWhen(
  on200: (pet) => pet.name,
  orElse: (result) => 'status ${result.status}',
);
```

- HTTP error statuses do not throw: they are variants.

## Servers

`ApiServers` (`<Name>Servers`) has a static function per entry of the document's top-level `servers`, in order: `server1()`, `server2()`, …, documented with the server's description. A document without `servers`, or with `servers: []`, is served at `/`, as OpenAPI says: its `server1()` returns `/`.

- Each variable is a named argument of type `String`, by its name in lowerCamelCase (`base-path` is `basePath`). Its default is the variable's `default`, which OpenAPI requires: a variable without one, or whose default is not a string, is an error.
- A name in braces in the URL (`{region}`) that `variables` does not have, which OpenAPI does not require it to, is a `required String` argument without a default. These come after the variables, in the order the URL first names them; their values are yours to give.
- Where a variable has an `enum`, the strings it lists are its values, and any other throws `ArgumentError`.
- The function returns the URL with the values put in, as a `Uri`. A relative URL (`/v2`) is returned as it is: it resolves against where the document is served, which only you know.

An operation whose `servers` are not empty, or else whose path item's are not, is not served by the document's servers. Its own replace its path item's, and an empty `servers: []` is read as absent.

- Its class takes `required Uri server`, where it is sent, in place of the client's base URL: `api.uploadAsset(server: UploadAssetServers.server1(), …)`.
- `UploadAssetServers` (`<Operation>Servers`) has a static function per server of the operation, as `ApiServers` has for the document's, with the same rules.
- They are where the document says it is served, not the only URLs that serve it. So `server` takes any `Uri`: another deployment's (GitHub Enterprise Server), a proxy's, a mock's, or the origin of a URL an earlier response gave (`upload_url`).
- The URL is built as with a base URL (see [URL](#url)), and `toString` leaves the server out as it leaves the base URL out.

## Exceptions

- **`IgataStatusException<R extends IgataOtherResult>`**: `dataOrThrow` on a result without the data asked for, `R` the operation's others (`GetPetResultOther`).
  - It has `result` (the variant; an `IgataOtherResult` where `R` is not named, `on IgataStatusException catch (e)`), `response` (the result's) and `statusCode`.
  - Its `toString` is `IgataStatusException: status 404`.
- **`IgataResponseBodyException`**:
  - a body that is not UTF-8 (`body is not UTF-8`) or not JSON (`body is not valid JSON`) where JSON is documented;
  - a multipart or form body that cannot be read (see [Bodies that cannot be read](#bodies-that-cannot-be-read)): `a multipart body without a boundary`, `a multipart body without its closing delimiter`, `a part without a name`, `a part not in base64`, `a part not in quoted-printable`, `a part of an unknown content-transfer-encoding, x-uuencode`, `$.name: an unknown charset, x-mac`, `$.name: not us-ascii`, `a form body with a malformed percent-encoding`, `$.filter: child has both a value and keys`, `$.meta: not valid JSON`;
  - a JSON value the type does not admit (`$.items[1].id: expected an integer, got a string`, see [types](types.md#decoding));
  - for a stream, the error that ends it (see [How a stream is read](#how-a-stream-is-read)).

  It has `response`, `message` and `cause`. Its `toString` is `IgataResponseBodyException (status 200): body is not valid JSON`.
- **`IgataResponseHeaderException`**: a header getter on a response without the header its document requires (`missing`), or whose text its type does not admit (`$: expected an integer, got a string`, `$: expected keys and values`, `$: expected key=value pairs`, `$: not JSON`, see [Response headers](#response-headers)).
  - It has `response`, `header`, `message` and `cause`.
  - Its `toString` is `IgataResponseHeaderException (status 200, X-Rate-Limit): $: expected an integer, got a string`.
- **`IgataPathParameterError`**: a path segment that is empty, `.` or `..` once its parameters are put in (see [Values left out](#values-left-out)). It is an `ArgumentError` with `parameter` (the name of the segment's first parameter) and its value, thrown before `fetch` is called.
- **`ArgumentError`**, thrown before `fetch` is called:
  - a `contentType` the body cannot be sent as (see [Headers and bodies](#headers-and-bodies));
  - a header of a part that the call does not give, or that cannot be sent (see [Headers of parts](#headers-of-parts)), its `content-type` too (see [Binary content](#binary-content)). Of a body sent item by item (a multipart body with an `itemSchema`), the body's stream throws it as it reaches the part, while the request is sent. So it does at an event whose `event`, `id` or `retry` has a line break (see [Headers and bodies](#headers-and-bodies)).

  A server function also throws it for a variable's value its `enum` does not list (see [Servers](#servers)).

An exception the `IgataHttpFetch` throws (a network failure, a timeout) reaches the caller as it is.

## Tests

```dart
import 'dart:convert';

final fake = ApiClient.fake(
  (operation) => switch (operation) {
    GetPetOperation(:final id) => IgataRawResponse(
      statusCode: 200,
      body: utf8.encode('{"id": $id, "name": "Tama"}'),
    ),
    PutPetOperation() => PutPetResult204(IgataRawResponse(statusCode: 204)),
  },
);
```

- `ApiClient.fake(handler)` answers operations without HTTP, and is an `ApiClient`: pass it where the code under test takes one.
- Its `withHeaders`, `withContext` and `withFetch` return it as it is, so code that calls them runs against it unchanged. Its `withSend` wraps it, as a real client's does, so a retry or cache of `withSend` is tested against it.
- The handler receives the operation as the document's sealed type, so its `switch` is checked for exhaustiveness and stops compiling when the document gains an operation.
- The handler returns (or completes with) an `IgataRawResponse`, which the operation decodes as a real one, or the operation's result itself; anything else is a `StateError`. A stream's response may have its body in `body` (`utf8.encode('data: hi\n\n')`) or in `bodyStream`.
- To check the requests themselves, give an `ApiClient` an `IgataHttpFetch` that records them, or call `toRawRequest(baseUrl)`.

## Owning the runtime

- `igata init` writes `client.dart` into your project, and `generate` writes it into the output directory where there is none. Neither overwrites it but `init --force`, and `generate --check` does not compare it. It is yours: edit it as you like.
- Its first line, and an adapter's, names the igata that wrote it (see [CLI](cli.md#output-files)).
- The generated operations refer to the constant `igataRuntimeVersion1`, so generated code and a runtime of incompatible versions do not compile together. After upgrading igata, run `igata init --force` (with the same `-o`) and reapply your edits.

## Requests

How `toRawRequest` builds the request an operation sends.

### URL

- The base URL's path is kept, without its trailing `/`, and the operation's path goes after it: `https://api.example.com/v1` and `/pets/{id}` send `https://api.example.com/v1/pets/1`. The base URL's query is kept, before the operation's, joined with `&`.
- Without a base URL, the URL is the operation's path and query only: `/pets/1?include=owner`.
- A base URL without a scheme, as a relative server URL is (`/v2`, `//api.example.com/v2`), gives a URL as relative: `/v2/pets/1`, `//api.example.com/v2/pets/1`, for the `IgataHttpFetch` to resolve.
- The path's own text is sent as written, but a character a path cannot hold as it is, which is percent-encoded from its UTF-8 bytes (`/bücher` is `/b%C3%BCcher`). Its `/`s are kept, a trailing one too: `/` sends `https://api.example.com/v1/`.
- What follows a `?` in a path key (OpenAI's `/responses?beta=true`) is query, as OpenAPI appends the path to the server's URL, where `?` starts the query. It is sent as written, before the parameters, and is part of `queryParametersAll` and `toString`.
- What follows a `#` in a path key (`/files/{id}#add_shared_link`, which tells it from `/files/{id}`) is the URL's fragment, which HTTP does not send: it is left out, with a parameter it may have. A `#` or `?` in the name of a parameter (`{id#}`) starts neither.

### Parameters

- An operation's parameters are its path item's and its own. Its own replace a path item's of the same `in` and `name`: header names are compared without case, as HTTP compares them, and an `in: querystring` one whatever its name, as a request has one query.
- Required parameters come first, each group in document order. A path parameter is required whatever its `required` says, as the path cannot be built without it.
- A parameter whose `in` is none of `path`, `query`, `header`, `cookie` (and `querystring` in 3.2) is left out. So are header parameters named `Accept`, `Content-Type` or `Authorization`, as OpenAPI requires: set those in `IgataHttpFetch`.

#### Styles

- A parameter's `style` and `explode` are OpenAPI's:
  - path: `simple` (default), `label` or `matrix`;
  - query: `form` (default, exploded), `spaceDelimited`, `pipeDelimited` or `deepObject`;
  - header: `simple`;
  - cookie: `form` (default, exploded) or `cookie` (3.2, exploded by default).
- An array is joined by the style's delimiter, or repeated where exploded. An object is its keys and values, or `key=value` pairs where exploded. In `deepObject` it is `filter%5Bname%5D=n`; an object in it nests its keys (`filter%5Bowner%5D%5Bname%5D=o`), and an array in it repeats its key (`filter%5Btags%5D=a&filter%5Btags%5D=b`).
- A number or boolean is its text (`1`, `1.5`, `true`). An object or array inside an array or object is its JSON, but where `deepObject` nests it.
- In a parameter, a response header or an Encoding Object, these are errors: a `style` that is not a string, an `explode` or `allowReserved` that is not a boolean, and an Encoding Object's `contentType` that is not a string.

#### Percent-encoding

- Values are percent-encoded as RFC 6570 does: every character but the unreserved ones (letters, digits, `-`, `.`, `_`, `~`; `(` is `%28`). The delimiters the style puts between them are not, but `[`, `]` and `|` are, as OpenAPI requires (`ids=1%7C2`).
- A `|` or space in a value of the `pipeDelimited` or `spaceDelimited` style is encoded as the delimiter is, so it cannot be told from it. OpenAPI leaves it to you to encode it otherwise first.
- `allowReserved: true` keeps the characters RFC 3986 reserves and the percent-encoded triples (`%2F`) as they are, as RFC 6570's reserved expansion does. It still encodes those OpenAPI says applications encode where the value is, and a `%` without two hex digits (`%25`). It applies:
  - to a query parameter, and to each property of a form (`application/x-www-form-urlencoded`) its Encoding Object gives it. These keep all but `#`, which ends a query, `[` and `]`, which it may not hold, and `&`, `=` and `+`, which a form reads (`%23`, `%5B`, `%5D`, `%26`, `%3D`, `%2B`);
  - in 3.2, where it applies wherever the style percent-encodes, also to a path parameter. That keeps all but `/`, `?` and `#`, which OpenAPI's path templating does not let its value hold, and `[` and `]` (`a/b` is `/files/a%2Fb`);
  - in 3.2, to a cookie of the `form` style, which keeps all but `&`, `=`, `;` and `,`.

  Elsewhere (a header; in 3.0 and 3.1 a path or a cookie) it has no effect.

#### Values left out

- A parameter left out (`null`) is not sent. Nor is a `null` item of an array or field of an object, nor an array or object left with no item or field (`[]`, `{}`, `[null]`). RFC 6570 reads them as undefined, which expands to nothing, in a path too (a path parameter whose schema admits `null`).
- In the `matrix` style, an empty value has no `=` (`;color`), and the parameter's name is percent-encoded (`;my%20tag=a`).
- A path segment that is empty, `.` or `..` once its parameters are put in would reach another endpoint. `toRawRequest` then throws `IgataPathParameterError`, naming the segment's first parameter, before anything is sent.
  - The segment is checked whole: `/files/{name}.json` with an empty `name` sends `/files/.json`.
  - A value of `allowReserved` keeps `%2e`, which a URL reads as a dot: `%2e` and `.%2E` throw too.

#### Headers, cookies and `content`

- Header parameters are sent with lower-case names, their values as text:
  - In 3.2, values are sent as given: OpenAPI 3.2 says not to percent-encode headers, and to give a value that needs quoting or escaping quoted or escaped.
  - In 3.0 and 3.1, whose `simple` style is RFC 6570's, each value and key is percent-encoded as a path's is (`a b` is `a%20b`, a comma in an item `%2C`).
  - A header defined by `content` is its text as given, in each version.
- Cookie parameters are joined in one `cookie` header with `; `:
  - one of the `form` style as RFC 6570 serializes it, percent-encoded, an exploded array's or object's pairs joined with `&` (`trail=x&trail=y`, as OpenAPI's form style does; its Appendix D notes that cookies want `; ` there, which the `cookie` style gives);
  - one of the `cookie` style as RFC 6265 writes cookies, not percent-encoded, an exploded array's or object's pairs each a cookie (`trail=x; trail=y`), so a value that needs escaping is given escaped.
- A parameter defined by `content` is a `String`: the text its media type serializes to, which you pass, sent as any string parameter is. With `application/x-www-form-urlencoded` it is its schema's type, serialized as a form (below).
- The `in: querystring` parameter (3.2) is the whole query after the path's. It is an object for `application/x-www-form-urlencoded`, serialized as a form; for any other media type, the text of the query, already encoded, sent as written.

### Headers and bodies

- `accept` lists the media types of every response of the operation whose content is read (see [Results](#results)), without parameters, in document order, once each. An operation whose responses have none sends no `accept`.
- A body is encoded by its media type:
  - JSON (`application/json`, `+json`, and the ranges `*/*` and `application/*`): the value's JSON, as UTF-8.
  - JSON Lines (`application/jsonl`, `application/x-ndjson`) and JSON text sequences (`application/json-seq`, `+json-seq`): a `Stream` of items (see [Streams](#streams)). Each is sent as the stream gives it, as its JSON and a line feed (`\n`), after a record separator (U+001E) in a JSON text sequence, in UTF-8. The body is a `bodyStream`, sent chunked.
  - Text (`text/*`, `application/xml`, `+xml`): the string as UTF-8.
  - `text/event-stream`: a `Stream` of events (see [Streams](#streams)). Each is sent as the stream gives it, from its object (an `IgataServerSentEvent`'s `toJson()`, or the `itemSchema`'s type as JSON): its `event`, `id` and `retry` lines where it has them, a `data:` line for each line of its `data` (split at `\r\n`, `\n` or `\r`; its JSON text where it is not a string), and an empty line, in UTF-8. The body is a `bodyStream`, sent chunked. An `event`, `id` or `retry` with a CR or LF, which its one line cannot hold, ends it with an `ArgumentError` while the request is sent.
  - `application/x-www-form-urlencoded`: the pairs of each field of the object, joined with `&`, as OpenAPI 3.0.4, 3.1.1 and 3.2 say:
    - a string, number or boolean is its text, an object its JSON (`address=%7B%22city%22%3A%22Oslo%22%7D`), and an array a pair for each of its items, an object or array in it as its JSON. `null` is left out. A `contentType` its `encoding` states is not read;
    - a field whose `encoding` states `style`, `explode` or `allowReserved` is serialized as a query parameter is, by them (`form`, exploded, where it does not state them).
  - `multipart/*`: see [Multipart bodies](#multipart-bodies).
  - Any other media type (`application/octet-stream`, `image/png`): the `IgataBinaryContent` as it is. So is a wildcard's (`*/*`) body whose schema is binary.
- A body of several media types is a sealed class with a variant per media type, named after its kind (`ReplaceItemBodyJson(item)`, `ReplaceItemBodyText(text)`; `JsonLines`, `JsonSeq`, `Events`, `Form`, `Multipart`, `Bytes`). Media types of the same kind (JSON, JSON Lines, JSON text sequences, text, form, multipart, bytes), Dart type (a `typedef` is the type it names) and `encoding` are one body, or one variant. The `encoding` is compared as it is read: the style and explode of a form's or multipart field serialized in its style, the media type of a multipart field's parts.
- `content-type` is the media type the body is sent as, as written, parameters included (`text/plain; charset=utf-8`), a multipart body's with the boundary added (`multipart/form-data; boundary=…`).
- Where the body, or a variant of it, can be sent as more than one media type (one body of several, or a range: `text/*`, `image/*`, `*/*`), the operation takes `contentType`, the one to send. It is one of its media types, or one a range of them covers (`image/png` for `image/*`), compared without parameters, in any case, and sent as written (a multipart one with the boundary).
  - Left out (`null`), it is the first media type, or for a range: `application/json` for JSON (`*/*`, `application/*`), `application/octet-stream` for bytes under `*/*` or `application/*`, `text/plain` for `text/*`, `multipart/form-data` for `multipart/*`. Another range (`image/*`) has none.
  - The body is encoded by the kind of the media type the document gives, whatever `contentType` names.
  - `toRawRequest` throws `ArgumentError` before anything is sent where `contentType` is none of the media types of the body (of its variant), is itself a range, or is left out where the range names none. Without a body, `contentType` is not read.
- An optional body left out (`null`) sends no body and no `content-type`. One whose schema admits no value (`Never`, so the body is `Null`) is always left out.
- A required parameter or body that admits no value is `Never`: no call makes that operation, nor the variant of a media type that admits none, and a multipart stream with item headers whose items or required headers admit none has no items. `operations.igata.dart` then ignores `dead_code` and `receiver_of_type_never`, which the code that would read it has.
- A request body on GET or HEAD is left out (a browser cannot send one, and OpenAPI 3.0 has consumers ignore it), with a warning where it is required.
- One on any other method is kept, on DELETE in 3.0 too, although OpenAPI 3.0 has consumers ignore a body where HTTP/1.1 leaves its meaning open. Clients send it, 3.1 permits it, and APIs require one (GitHub's, in its 3.0 description as in its 3.1 one), whose calls could not be made without it.

### Multipart bodies

- A `multipart/*` body is one part per field, in the object's order, with `content-disposition: form-data; name="<field>"`. An array repeats the field.
  - Binary content (`format: binary`, an `IgataBinaryContent`) is a file part (see [Binary content](#binary-content)); a string, number or boolean a text part; any other value its JSON text with `content-type: application/json`. `null` is left out.
  - The field's `encoding` gives its parts their `content-type` where its `contentType` is one media type, not a range or a list (`image/*`, `image/png, image/jpeg`). `encoding: { sdp: { contentType: application/sdp } }` sends the text part `sdp` with `content-type: application/sdp`. It takes the place of a text part's none and a JSON part's `application/json`, and of a file part's where its `IgataBinaryContent` names none.
- In 3.1 and 3.2, a `multipart/form-data` field whose `encoding` states `style`, `explode` or `allowReserved` is serialized as a form's field of that style is, its `contentType` ignored, as OpenAPI says.
  - Each of its pairs is a text part, not percent-encoded (OpenAPI 3.2 says so; `allowReserved` has no effect): `encoding: { tags: { explode: false } }` sends `tags` as one part `a,b`, `deepObject` sends `meta[k]`, and an exploded object a part for each of its fields.
  - Binary content is a file part whatever the style.
  - 3.0, which applies `style` to `application/x-www-form-urlencoded` only, and other multipart types, ignore it.
- In 3.2, a multipart body that is an array (`multipart/mixed`, `multipart/related`) is its items, one part each, in order, without `content-disposition` (but a file part's `attachment; filename="…"`).
  - Binary content is a file part, a string, number or boolean a text part, and any other value (`null` too, and an array, which is one part) its JSON text with `content-type: application/json`.
  - Each part's `content-type` is the media type its position's entry in `prefixEncoding` names, or past them `itemEncoding`'s, where it is one media type.
- A `multipart/form-data` body that is an array names its parts by the `Content-Disposition` header (in any case) of those Encoding Objects' `headers`, as OpenAPI says it must. `prefixEncoding: [{ headers: { Content-Disposition: { schema: { const: 'form-data; name="image"' } } } }]` sends its first part with `content-disposition: form-data; name="image"` (a file part's with its `filename` too). It is an error unless:
  - the header's `schema`, or its `content`'s, admits one string (`const`, or an `enum` of one);
  - that string is `form-data` with a `name` (a quoted string's `\"` read as `"`);
  - every part the array's type admits has one: each of a tuple's, and past `prefixEncoding` `itemEncoding`'s for any other array.
- `encoding` beside `prefixEncoding` or `itemEncoding` is an error, as OpenAPI says it must not be present.

#### Headers of parts

The headers an Encoding Object of a multipart body states for its parts (`headers`) are fields of the operation and of its method (see [typing rules](type-rules.md#headers-of-parts)), but `Content-Type`, which OpenAPI ignores, and a `multipart/form-data` part's `Content-Disposition`, which names it.

- `encoding: { files: { headers: { X-Checksum: … } } }` is `filesXChecksum`, sent with each part named `files`. `prefixEncoding`'s are `part0…`, sent with the part at that position, and `itemEncoding`'s `items…`, sent with each part past them.
- A field has one value, sent with each part it applies to. The field of a property whose type is a list, or of `itemEncoding` in a body that is an array, has one for each of its parts, in order (`filesXChecksum: ['c1', 'c2']`); a part past its values has none.
- Each header is written as a parameter in a header is (`simple`; percent-encoded in 3.0 and 3.1 where it has a `schema`), or, where it has `content`, as the text the call passes. It comes after the part's `content-type`, in the case the document writes (`X-Checksum: c1`). A `null` is none.
- A `Content-Disposition` takes the place of the one the part has (a file's `attachment; filename="…"`).
- A `Content-Transfer-Encoding` encodes the part's content (RFC 2045, in any case):
  - `base64`, in lines of 76 characters;
  - `quoted-printable`, every byte but the printable ones but `=` as `=XX`, in lines of 76 characters with soft line breaks;
  - `7bit`, `8bit` and `binary`, as it is;
  - a stream, as it comes.
- A header the document requires is required of the call where it is of the one body a required body is sent as.
- These throw `ArgumentError` before anything is sent: a part it applies to without its text, a value with a CR or LF, and another `Content-Transfer-Encoding`.
- A multipart body with an `itemSchema` has the headers of its parts in its items (see [Streams](#streams)).

### Binary content

The bytes a request sends, a binary body or a multipart part (see [types](types.md#media-types)), are an `IgataBinaryContent`:

```dart
IgataBinaryContent(bytes, filename: 'cat.png', contentType: 'image/png');
IgataBinaryContent.stream(file.openRead(), length: file.lengthSync(), filename: 'talk.mp3');
```

- `IgataBinaryContent(bytes, {filename, contentType})` sends `bytes`, a `Uint8List`.
- `IgataBinaryContent.stream(stream, {length, filename, contentType})` sends what `stream`, a `Stream<List<int>>`, gives while the request is sent, without holding it all in memory. `length` is the number of bytes it gives, where known.
- `bytes`, `stream`, `length` (the bytes' length, or the stream's as given), `filename` and `contentType` read them back.
- As a body it is sent as it is: its bytes as the request's `body`, or its stream as `bodyStream` (with `content-length` where its length is known). The media type of a body is the operation's (`contentType`, above); `filename` and `contentType` are a multipart part's.
- As a multipart part it is a file part: `filename="<its filename>"`, or `blob` where it has none (as a browser's `FormData` names a `Blob`). Its `content-type:` is its `contentType`, or else the media type the field's `encoding` names, or else `application/octet-stream`; one with a CR or LF throws `ArgumentError`, as [a header of a part](#headers-of-parts) does. A part that is a stream makes the multipart body a stream (`bodyStream`), whose length is known where every part's is.
- Two are equal where they have the same bytes (by content) or the same stream (the same object), and the same `length`, `filename` and `contentType`. `toString` is `IgataBinaryContent(1024 bytes, cat.png, image/png)` (`? bytes` for a stream of unknown length).

## Responses

How `decodeResponse` reads a response into its result's `data` and header getters.

### Response bodies

- A status with one media type reads the body as that type, whatever the response's `content-type`. With several, it reads it as the first one the `content-type` matches (the media type without parameters, in any case, or a range that holds it: `image/*`, `*/*`), or as the first one where none does or there is no `content-type`.
- `data` has the type the media types share. Where they differ it is a sealed class, `GetReportData200` (`<Operation>Data<status>`), with a variant per media type, named after its kind as those of [a request's body](#headers-and-bodies) are (`GetReportData200Json(report)`, `GetReportData200Text(text)`). Media types of the same kind and Dart type are one variant. A response that several operations refer to has one such class, named after the first of them. The variant is that of the media type the body is read as:

```dart
switch (await api.getReport().dataOrThrow) {
  case GetReportData200Json(:final value):
    show(value);
  case GetReportData200Text(value: final csv):
    save(csv);
}
```

- JSON is decoded from UTF-8 (an empty body is `null`) into the schema's type (see [types](types.md#decoding)).
- Text is a `String` (malformed UTF-8 replaced).
- JSON Lines, JSON text sequences and `text/event-stream` are a `Stream` of their items (see [Streams](#streams)).
- Any other media type is the `Uint8List`.

#### Multipart responses

- A multipart response (`multipart/*`) is its parts, split at the `boundary` of its `content-type`, decoded into the schema's type (an empty body is `null`), as a request's are written (see [Multipart bodies](#multipart-bodies)):
  - an object's fields by the `name` of each part's `content-disposition` (a quoted string's `\"` and `\\` read as `"` and `\`; `%22`, `%0D` and `%0A` as `"`, CR and LF, as a browser writes them). Several parts of one name, or the parts of an array field, are a list;
  - in 3.2, an array's items by position, `multipart/form-data`'s too.
- A part's bytes are decoded from its `content-transfer-encoding` (`base64`, `quoted-printable`; `7bit`, `8bit` and `binary` as they are). Its text is decoded from the `charset` of its `content-type` (UTF-8 where it names none, malformed bytes replaced).
- Each part is read by the type of its field or position:
  - binary content: its bytes (`Uint8List`);
  - a string: its text;
  - a value that cannot be a string (a number, a boolean, an object, an array): its text as JSON;
  - a value that can be more than one of these (`Object?`, a union, an enum of strings and other values, `String?`): its text as JSON where the part's `content-type` is JSON (`application/json`, `+json`), its text where it is text (`text/*`, `application/xml`, `+xml`) or it has none, and its bytes otherwise.
- A union body's field is read as any of its members that name it reads it. An object or an array is read as each member's fields or items are read, either where they differ: a field one member reads as a string and another as a number is read as a value that can be either, and a field one member reads as an object and another as a number as JSON.
- The Encoding Objects say nothing of how parts are read, as the parts carry their own headers.
- But in 3.2, the headers they state for the parts (`headers`, but `Content-Type` and a `multipart/form-data` part's `Content-Disposition`) are getters of the result, as its response's headers are, read from the body when called (see [typing rules](type-rules.md#headers-of-parts)):
  - `filesXChecksum`: the header of each part named `files` (a `List`) where the property's type is a list, else of the first (`null` where there is none);
  - `part0…`: of the part at that position (`null` where there is none);
  - `items…`: of each part past `prefixEncoding` (a `List`).

  A part without it is `null` in them, and there is none where the response's content-type is another media type. A part without a header the document requires, or with a text its type does not admit, throws `IgataResponseHeaderException` (`missing in the part $.files[1]`, `$: expected an integer, got a string, in the part $[0]`).
- And in 3.2, a field of a `multipart/form-data` response whose Encoding Object states a `style`, `explode` or `allowReserved` is read from the parts that style writes, as a request's are written:
  - an array not exploded is split from its one part at `,` (`form`), a space (`spaceDelimited`) or `|` (`pipeDelimited`); an exploded array is its parts;
  - an object not exploded is its key and value pairs split from its one part at `,`; an exploded one is the parts named by its fields that the body does not name itself; a `deepObject` is its parts named `name[key]` (`name[key][key]` for an object in it);
  - binary content is its parts, in any style.

#### Form responses

- A form response (`application/x-www-form-urlencoded`) is decoded into the schema's type (`Map<String, Object?>` without one; an empty body has no fields).
- Its pairs are split at `&`, and each name and value is percent-decoded (`+` a space, UTF-8 with malformed bytes replaced; a pair without `=` an empty value).
- Each field is read as a multipart part without a `content-type` is: an object from its JSON, and several pairs of one name as an array. In 3.2 one whose Encoding Object states `style`, `explode` or `allowReserved` is read in that style, as above (the delimiters as written: `%20` or `+`, `%7C`, before the pieces are decoded); 3.0 and 3.1 apply Encoding Objects to requests only.

#### Bodies that cannot be read

These are an `IgataResponseBodyException`:

- a multipart body without a `boundary`, or without its closing delimiter;
- a part of an object without a name;
- a part in an unknown `content-transfer-encoding`, or not in its own;
- a part in a `charset` Dart does not know, or not in its own;
- a form body with a `%` not followed by two hex digits;
- a `deepObject` key with both a value and keys;
- a value read as JSON that is not.

### Streams

The content of a sequential media type, as OpenAPI 3.2 calls them, is a `Stream` of its items, read as they arrive:

| Media type | An item | Without `itemSchema` |
| --- | --- | --- |
| JSON Lines: `application/jsonl`, `application/x-ndjson` | a JSON value per line (up to `\n`); a line of white space is none | `Object?` |
| JSON text sequences: `application/json-seq`, `+json-seq` | a JSON value after each record separator (U+001E), up to the next; white space alone is none | `Object?` |
| `text/event-stream` | an event | `IgataServerSentEvent` |
| `multipart/*` with an `itemSchema` (3.2) | a part | — |

```dart
final result = await api.watchEvents();
if (result case WatchEventsResult200(:final data)) {
  await for (final event in data) {
    print('${event.event}: ${event.data}');
  }
}
```

- `data` (or the `value` of its variant, where the response has media types of other types too) is `Stream<T>`, where `T` is the type of the media type's `itemSchema` (3.2), or else the one above (see [typing rules](type-rules.md#streams)).
  - A JSON sequence's items are read from UTF-8 as JSON into `T`.
  - An event with an `itemSchema` is read into `T` from the object OpenAPI makes of it, its `toJson()`.
  - A part is read as a multipart array's item is (see [Multipart responses](#multipart-responses)), after a preamble and up to the closing delimiter (an empty body has none).
- A multipart request body with an `itemSchema` (3.2) is a `Stream<T>` too. Each item is sent as the stream gives it, as one part, as a multipart array's item is (see [Multipart bodies](#multipart-bodies)), named and typed by its position's `prefixEncoding` entry or else `itemEncoding`. The body is a `bodyStream`, sent chunked.
- Where the Encoding Objects of such a body state headers for its parts (`headers`, as [Headers of parts](#headers-of-parts) says), each item is a record of its value and those headers, by name, read from its part or sent with it: `Stream<({Uint8List value, String contentRange})>` for `itemEncoding: { headers: { Content-Range: { required: true, … } } }`.
  - A header is the one of its name (in any case) in every Encoding Object that states it, which must read it alike (its type, `explode` and `content`), or it is an error.
  - It is `null` where the part has none, but where it is required in `itemEncoding` and in every entry of `prefixEncoding`.
  - A part without one it requires, or with a text its type does not admit, ends the stream with an `IgataResponseHeaderException`.

#### Events

- A `text/event-stream` is read as the HTML standard reads one: as UTF-8 (malformed bytes replaced, a leading byte order mark dropped), in lines that end at `\r\n`, `\n` or `\r`.
  - A line that starts with `:` is a comment.
  - Any other is a field: its name before the first `:` and its value after it, without one space that follows the `:`. A line without `:` is a name with an empty value.
  - An empty line ends an event.
  - Fields other than `data`, `event`, `id` and `retry` are ignored.
  - An event is one where it has `data`; one the body ends before its empty line is not.
- `IgataServerSentEvent(data, {event, id, retry})` has:
  - `data`: the values of its `data` lines joined with `\n`;
  - `event`: the value of its last `event` line; `null` where it has none or that is empty, which is the type `message`;
  - `id`: the last event ID, the value of the last `id` line, in this event or one before it; `null` where there is none or it is empty; a value with U+0000 is ignored;
  - `retry`: the value of its last `retry` line of digits only, as an `int`, the reconnection time in milliseconds; a value too large for an `int` is ignored.
- `toJson()` is `{"data": …}` with `event`, `id` and `retry` where they are not `null`. `==` compares the four, and `toString` is `IgataServerSentEvent({"data":"hi","event":"ping"})`.

#### How a stream is read

- The stream gives each item once its end has arrived, and ends with the body.
- These end it with an `IgataResponseBodyException`, after the items before it:
  - a value its type does not admit (`$[2].id: expected a string, got a number`, the item counted from 0);
  - a JSON sequence's item that is not JSON (`$[2]: not valid JSON`);
  - a JSON sequence that is not UTF-8 (`body is not UTF-8`);
  - a multipart body without a boundary or its closing delimiter, or a part that cannot be read (as [Bodies that cannot be read](#bodies-that-cannot-be-read) says).
- An error of the body itself (a lost connection) ends it as it is.
- The body is read once, when the stream is listened to. Cancelling the subscription closes the response at once, also while no item arrives. A stream that is not listened to keeps the response open.
- An operation with such a response sends its request with `streamResponse: true`, which asks the `IgataHttpFetch` for the body as it arrives (`IgataRawResponse.bodyStream`).
- `readsStream(response)` says whether `decodeResponse` reads a response as a stream, by its status and content-type, as `decodeResponse` picks the media type. Where it does not (a JSON error), `send`, of a client or a fake, reads the `bodyStream` whole first.
- A response whose body is in `body` gives a stream of the items in it.

### Response headers

- A variant whose response lists `headers` has a getter for each (but `Content-Type`, which OpenAPI says to ignore), named as a member is from the header's name (`X-RateLimit-Limit` is `xRateLimitLimit`, see [typing rules](type-rules.md#names)), of its schema's type.
- A header defined by `content` has its media type's schema's type where that is JSON (`Object?` without a schema), read from the text as JSON. For any other media type it is a `String`.
- A getter reads the header when it is called, from `response.header(name)` (its values joined with `, `, `Set-Cookie`'s one a line). It is `null` where the response does not have it, unless its `required` is `true`: then its type is not nullable, and a response without it throws `IgataResponseHeaderException`.
- The text is read in the `simple` style, the only one OpenAPI gives headers:
  - a string is the text;
  - a number or boolean is the JSON value it writes;
  - an array is its parts between commas (`1,2`, `1, 2`);
  - an object is its keys and values between commas (`R,100,G,200`), or its `key=value` parts where `explode` is `true` (`R=100,G=200`), each value read by its property's type;
  - an array or object inside one of them is its JSON text (`[1,2],[3]`), as the request side writes it;
  - the value of a union, of an enum of values of several types, and of `Object?` is the text.
- A comma inside the JSON text of an array or object does not split the text. Each part is trimmed, and an empty text is an empty array or object.
- `Set-Cookie`, whose values hold commas and are each sent in a header of their own, is split into those values, as OpenAPI 3.2 says: `lang=en-US; Expires=Wed, 09 Jun 2021 10:18:14 GMT` is one item of an array, or the field `lang` of an object with `explode: true`. A string is the values, one a line.
- In 3.0 and 3.1, which percent-encode it (see [Headers, cookies and `content`](#headers-cookies-and-content)), each part, key and value is percent-decoded once the text is split (`+` is a plus sign). A text that is not percent-encoded throws (`$: not percent-encoded`). In 3.2 the text is read as it is.
- A text its type does not admit throws `IgataResponseHeaderException`, which has `response`, `header` (the name) and `message` (`$: expected an integer, got a string`).
