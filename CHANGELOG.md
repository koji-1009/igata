## 0.1.0

- First release: `igata generate`, `check` and `init` for OpenAPI 3.0, 3.1 and 3.2 documents in JSON or YAML.
- Models as plain Dart, freezed or dart_mappable classes, over one JSON codec that decodes what each schema accepts and says where a value does not fit.
- Operations as values, with sealed results per status, sent by an `ApiClient` through one `HttpFetch` function; adapters for `dart:io`, `package:http` and `package:dio`.
- Streamed responses (`text/event-stream`, JSON Lines, JSON text sequences) as `Stream`s of their items, and webhooks and callbacks as classes that read the API's request and write the answer.
