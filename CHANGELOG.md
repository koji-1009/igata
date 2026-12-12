## 0.1.0

- First release: `igata generate`, `check` and `init` for OpenAPI 3.0, 3.1 and 3.2 documents in JSON or YAML.
- Models as plain Dart, freezed or dart_mappable classes, over one JSON codec that decodes what each schema accepts and says where a value does not fit.
- Operations as values, each with a sealed result: a variant per documented status, every one but the documented 2xx also an `<Operation>ResultOther`, and `dataOrThrow` and `dataOrNull` on the result and on its `Future`.
- A client per document, `ApiClient`, that sends its operations and no other's through one `HttpFetch` function, with `withHeaders`, `withContext`, `withFetch` and `withSend` for one request or for good, and `ApiClient.fake` for tests; `igata init` writes the runtime and an adapter for `dart:io`, `package:http` or `package:dio` into the project as its own source.
- Streamed responses (`text/event-stream`, JSON Lines, JSON text sequences) as `Stream`s of their items, and webhooks and callbacks as classes that read the API's request and write the answer.
- An agent skill, `skills/igata-openapi-client`, for projects that use a generated client.
