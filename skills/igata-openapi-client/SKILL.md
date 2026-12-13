---
name: igata-openapi-client
description: >-
  Use when a Dart or Flutter project calls an HTTP API through a client that
  igata generates from an OpenAPI 3.0 / 3.1 / 3.2 document, or sets one up:
  running igata generate, check or init and editing igata.yaml; choosing the
  plain, freezed or equatable serializer; building an ApiClient over an
  HttpFetch (the dart:io, http or dio adapter); calling operations and
  switching over their sealed results; sending optional and nullable
  properties with Omittable; handling ApiStatusException, ResponseBodyException,
  ResponseHeaderException and PathParameterError; adding authentication,
  timeouts, cancellation, retries or logging with HttpFetch wrappers,
  withHeaders, withContext, withFetch and withSend; and testing with
  ApiClient.fake.
---

# Using an igata client

igata turns an OpenAPI document into Dart: the schemas as types with their JSON codec, and one class per operation that an `ApiClient` sends through a single `HttpFetch` function.
The generated files are rewritten by every `igata generate`; the runtime and the adapter are the project's own code.

| File | What it is | Edit it? |
| --- | --- | --- |
| `api.dart` | the barrel: exports the three files below | no, generated |
| `models.igata.dart` | the schemas: classes, sealed unions, enums, typedefs | no, generated |
| `operations.igata.dart` | the operations, their results, `ApiClient` (`= IgataClient<ApiSchema>`), `ApiServers`, the `ApiOperations` extension | no, generated |
| `client.dart` | the runtime: `IgataClient`, `HttpFetch`, `RawRequest`, `RawResponse`, `ApiResult`, exceptions | yes, written once |
| `io_fetch.dart`, `http_fetch.dart`, `dio_fetch.dart` | an `HttpFetch` over `dart:io`, `package:http` or `package:dio` | yes, written once |

`Api` in the names (`ApiSchema`, `ApiClient`, `ApiServers`, `ApiOperations`) is the `name` option; a project may use another. The first line of `client.dart` and of an adapter names the igata version that wrote it (`// Written by igata 0.1.0. This file is yours to edit.`).

## Commands

```sh
dart pub add dev:igata
dart run igata init -o lib/api -a http --config  # client.dart, http_fetch.dart, ./igata.yaml
dart run igata generate                           # input and output from igata.yaml
dart run igata generate openapi.yaml -o lib/api   # or named on the command line
dart run igata check                              # CI: exit code 1 when generate would change a file
```

- `igata.yaml` keys: `input`, `output` (both relative to the file), `serializer` (`plain`, `freezed`, `equatable`), `naming` (`operation-id`, `method-path`), `name`, `client`, `loose_nullable`, `binary_format` (read 3.1 and 3.2 `format: binary` as bytes), `omittable`, `omit_version` (leave the version out of each file's first line). Command-line options win.
- After the document changes, run `generate` again; never edit the generated files.
- After upgrading igata, run `generate`, and refresh the runtime with `igata init --force` (same `-o`), then reapply local edits to it. A compile error that names an `igataRuntimeVersion` constant means `client.dart` and the generated files come from different versions.
- Warnings on stderr (`location: warning: message`) name the parts of the document a Dart type cannot say; generation still succeeds. Exit code 65 is an error in the document, at the location printed.
- `freezed` needs `freezed_annotation` in `dependencies` and `freezed` (4.x) and `build_runner` in `dev_dependencies`. Run `dart run build_runner build` after `generate`. The JSON codec is igata's in every serializer; freezed adds `==`, `hashCode`, `copyWith` and `toString`.
- `equatable` needs `equatable` (3.x) in `dependencies`, and no build step. The classes are plain's with `with Equatable` and `props` in place of their own `==`, `hashCode` and `toString`. A list or conditional of two members of one union infers `Object` (both have the union and `Equatable` as supertypes): write the type, `<Pet>[cat, dog]`.

## Sending operations

```dart
import 'package:http/http.dart' as http;

import 'api/api.dart';
import 'api/http_fetch.dart';

final api = ApiClient(
  baseUrl: Uri.parse('https://api.example.com/v1'), // or ApiServers.server1()
  fetch: httpFetch(http.Client()),
);

Future<void> show(int id) async {
  final result = await api.getPet(id: id);
  switch (result) {
    case GetPetResult200(:final data):
      print(data.name);
    case GetPetResult404():
      print('no such pet');
    case final GetPetResultOther other:
      print('status ${other.status}');
  }
}

Future<Pet> pet(int id) => api.getPet(id: id).dataOrThrow;
```

- Each operation is a method of the extension `ApiOperations` on `ApiClient`, named after its `operationId` in lowerCamelCase, or after its method and path without one (`GET /users/{id}` is `getUsersById`). Path, query, header and cookie parameters are named arguments (required ones `required`), and the request body is `body`. Where the body can be sent as more than one media type (several of one kind, or a range such as `image/*`), `contentType` names the one to send (`contentType: 'image/png'`); left out, it is the first, or the range's default (`application/json` for `*/*`), and a range with none (`image/*`) throws `ArgumentError`.
- Bytes sent (a binary body, a multipart file part) are a `BinaryContent`: `BinaryContent(bytes, filename: 'cat.png', contentType: 'image/png')`, or `BinaryContent.stream(file.openRead(), length: file.lengthSync(), filename: 'talk.mp3')` to send a file without reading it into memory. A part's `filename` is `blob` and its `content-type` the field's `encoding`'s, or else `application/octet-stream`, where the `BinaryContent` names none; APIs that read the file's type from its name need `filename`.
- The same call as a value: `api.send(GetPetOperation(id: id))`. Operations compare by their fields, every argument, so the operation is the key of an in-memory cache; `canonicalKey` (`GET /pets/1?include=owner`) names the request without the host, headers, cookies, body or server, for logs.
- `ApiClient` sends only this document's operations: another document's operation does not compile. Take an `ApiClient` wherever code sends them; never `IgataClient<…>` spelled out.
- For one request, or a client to keep: `api.withHeaders({'idempotency-key': key})` (over the operation's own headers, a later one over an earlier), `api.withContext(cancelToken)` (passed to the `HttpFetch` as `request.context`; the dio adapter cancels with a `CancelToken`), `api.withFetch((next) => …)`, `api.withSend((next) => …)` (wraps sending each operation: retry `QueryOperation`s only, cache keyed by the operation), `withOrigin`, `withBaseUrl`. Each keeps what the others set.
- `baseUrl` keeps its path (`/v1` above). The `dart:io` and `http` adapters need an absolute one. With `dioFetch(dio)`, leave `baseUrl` out to send relative URLs that dio puts under its own `BaseOptions.baseUrl`.
- `ApiServers.server1()`, `server2()`, … are the document's top-level servers as `Uri`, with their variables as named arguments.
- An operation with servers of its own (an upload host) is sent to its `server` argument, not the client's `baseUrl`: `api.uploadAsset(server: UploadAssetServers.server1(), …)`, or any `Uri` that serves it.

## Results

- Every operation returns a sealed `<Operation>Result`, one variant per documented status: `GetPetResult200`, `GetPetResult4XX` for a range, `GetPetResultDefault` for `default`, and, when there is no `default`, `GetPetResultUnexpected` for the statuses the document does not list. A response to HEAD and a 204, 205 or 304 have no content in HTTP, so their variants have no `data`; one of those statuses the document lists only through a range or `default` with content is `Unexpected` too. A `switch` over them is checked for exhaustiveness.
- Each variant has `status`, `response` (the `RawResponse`) and, where the status has content, `data` of its schema's type. Headers the response lists are getters of their schema's type, read when called (`result.xRateLimitRemaining`, `null` where not sent); a header text its type does not admit, or a required header not sent, throws `ResponseHeaderException`.
- Every variant but the documented 2xx ones (`default` and `Unexpected` too, even of a 2xx status) extends `GetPetResultOther`: `case final GetPetResultOther other:` handles them all, and keeps compiling when the document gains an error status.
- HTTP error statuses do not throw. `dataOrThrow` is the data of a 2xx status the document lists by its code or as `2XX`, and throws `ApiStatusException<GetPetResultOther>` (with `result` and `response`) for any other status; `switch (e.result)` over its others needs no 2xx case. Every `<Result>Other` implements `ApiOtherResult`, so generic code (a `withSend` wrapper) tells a result `dataOrThrow` returns for by `result is! ApiOtherResult`. `dataOrNull` is that data or `null`, and does not exist where the data is `void`, `Never` or `Null`; where the data can be `null` itself, a `null` does not tell a failure. Both also work on the `Future`: `await api.getPet(id: 1).dataOrNull`.
- A body the document's type does not admit throws `ResponseBodyException`, whose `message` says where (`$.items[1].id: expected an integer, got a string`); so does a body that is not JSON where JSON is documented.
- A `text/event-stream`, JSON Lines (`application/jsonl`, `application/x-ndjson`) or JSON text sequence (`application/json-seq`) response's `data` is a `Stream` of its items as they arrive: `ServerSentEvent`s (`data`, `event`, `id`, `retry`), JSON values, or the type of its `itemSchema` (3.2). Read it with `await for`, or cancel the subscription: a stream not listened to keeps the response open. An item its type does not admit ends the stream with `ResponseBodyException` (`$[2].id: …`). A JSON Lines request body is a `Stream` of items too.
- A path parameter of `""`, `.` or `..` throws `PathParameterError` before anything is sent. Network failures are the HTTP library's own exceptions, thrown by the `HttpFetch`.

## Models

- A class has a constructor with named arguments, `fromJson(Object? json, [String path])` (`path` is where `json` is, for the failure's message), `toJson()`, `copyWith`, `==`, `hashCode` and `toString`.
- A required property is a `required` argument. An optional property is `T?`, left out of the JSON when `null`. An optional property that admits `null` is `Omittable<T?>`: `const Omitted()` (the default) leaves the key out, `Present(null)` sends `null`, `Present(value)` sends the value. With `omittable: false` it is `T?` instead.
- A schema with `readOnly` properties has a second class for requests, `PetInput`, without them; responses use `Pet`, without the `writeOnly` ones.
- `oneOf` and `anyOf` are sealed classes: a member that is a named object schema implements the union itself (`Cat implements Pet`); any other member is a variant that holds it as `value` (`ScalarString('a')`). So is a schema of several `type`s, or of none whose keywords say more of a kind than any value of it (`{ properties: { a: { type: string } } }` is a class, `List<Object?>`, `String`, `num`, `bool` or `null`), and an object whose keys or values decide what else it has (`if` / `then` / `else`, `dependentRequired`, `dependentSchemas`) or which of its keys are there (`minProperties`, `maxProperties`): a class for each case (`OrderObject1`, `OrderObject2`), which `fromJson` picks by the keys and values it checks.
- A schema whose `typedef` would refer to itself (an array or map of itself) is a class that holds its value: `Nested([Nested([])])`, with `value`, `fromJson`, `toJson`, `==` and `hashCode`.
- `enum` and `const` values are Dart enums, and so are the values a schema's keywords fix (`maxLength: 0`, a `pattern` of fixed text such as `^(asc|desc)$`, bounds that admit one number); each value's `json` is the value.
- Decoding checks only what the Dart type holds: JSON kinds, required keys, listed values. `pattern`, lengths, ranges and `format` are not checked; validate them in your own code if they matter.

## Authentication, retries, logging

The document's `security` is not read. Wrap the `HttpFetch`, the request's own headers last so that `withHeaders` can override:

```dart
HttpFetch withToken(HttpFetch fetch, Future<String> Function() token) =>
    (request) async => fetch(
      request.copyWith(
        headers: {'authorization': 'Bearer ${await token()}', ...request.headers},
      ),
    );

final api = ApiClient(
  baseUrl: Uri.parse('https://api.example.com/v1'),
  fetch: withToken(httpFetch(http.Client()), readToken),
);
```

A `RawRequest` is a plain value (`method`, `url`, lower-case `headers`, `body` bytes, `context`), so a retrying wrapper can send it again as it is; not one with a `bodyStream` (a `BinaryContent.stream` sent), which can be read once. A request with `streamResponse` (an operation that reads a stream) gets its response's body as `bodyStream`, which a wrapper must not read. To retry by operation, use `withSend`: Dart has no generic function literal, so return a local function (`Future<R> send<R>(ApiOperation<ApiSchema, R> operation) …; return send;`). The package's `doc/recipes.md` has a token refresh, timeouts, cancellation, retries, logging and caching for each adapter.

## Tests

Code under test takes an `ApiClient`; `ApiClient.fake` is one, whose `withHeaders`, `withContext`, `withFetch`, `withOrigin` and `withBaseUrl` return it as it is (its `withSend` wraps it):

```dart
import 'dart:convert';

final fake = ApiClient.fake(
  (operation) => switch (operation) {
    GetPetOperation(:final id) => RawResponse(
      statusCode: 200,
      body: utf8.encode('{"id": $id, "name": "Tama"}'),
    ),
    PutPetOperation() => RawResponse(statusCode: 204),
  },
);
```

The handler receives the document's sealed operation type, so its `switch` stops compiling when the document gains an operation. It returns a `RawResponse`, which the operation decodes as a real one, or the operation's result itself.

## Receiving webhooks and callbacks

The API's `webhooks` and `callbacks` are requests it sends to a server you run. Each is a class read from the request, and a sealed class of the responses it expects:

```dart
Future<RawResponse> receive(RawRequest request) async {
  final hook = PetAddedWebhook.fromRawRequest(request); // a callback: PostSubscribeEventCallback
  await store(hook.body);
  return const PetAddedWebhookResponse200().toRawResponse();
}
```

- Turn your HTTP server's request into a `RawRequest` (`method`, `url`, lower-case `headers`, the body's bytes in `body`), and the `RawResponse` into its response.
- Its fields are its query, header and cookie parameters and its `body`, as the API sends them (so `readOnly` properties are there and `writeOnly` ones are not). A missing required parameter, or a value its type does not admit, throws `RequestParameterException`; a body that is not what the document says throws `RequestBodyException`.
- A response variant per documented status (`PetAddedWebhookResponse200`, `…Response4XX(statusCode)`, `…ResponseDefault(statusCode)`) takes its `body` and headers; `toRawResponse()` encodes them as an operation encodes a request.
- Verifying the API's signature is yours to do, from `request.headers` and `request.body`, before `fromRawRequest`.

## Not supported

Runtime validation, middleware (wrap `HttpFetch`), `security` and `securitySchemes`, `links`, `$ref`s fetched over the network, and Swagger 2.0. The full rules are in igata's `README.md` and `doc/` (`cli.md`, `client.md`, `recipes.md`, `types.md`, `serializers.md`), in the package directory that `.dart_tool/package_config.json` names.
