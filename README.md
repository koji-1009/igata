# igata

![igata: operations as values](doc/header.svg)

[![pub package](https://img.shields.io/pub/v/igata.svg)](https://pub.dev/packages/igata)
[![GitHub license](https://img.shields.io/github/license/koji-1009/igata)](https://github.com/koji-1009/igata/blob/main/LICENSE)
[![CI](https://github.com/koji-1009/igata/actions/workflows/ci.yml/badge.svg)](https://github.com/koji-1009/igata/actions/workflows/ci.yml)

igata turns an OpenAPI 3.0 / 3.1 / 3.2 document (JSON or YAML) into a typed Dart client, where every response status is a case the compiler checks.
Each operation is a value: a class of its arguments that knows the request it makes and the result it reads, sent by a client over any HTTP library.

- **Types follow the schema.** `oneOf` / `anyOf` are sealed classes, `enum` an `enum`, and a missing key is told from `null`.
- **Operations are values.** They compare by their arguments, so they key caches, and `ApiClient.fake` answers them in tests.
- **Statuses as cases.** `when` takes a function per documented status, given its typed body, so a status the document gains stops the build; HTTP error statuses never throw.
- **One function to wrap.** Requests go through one `IgataHttpFetch` function: authentication, retries and logging wrap it, with `dart:io`, `http` or `dio`.

## Install

```sh
dart pub add dev:igata http
dart run igata init -o lib/api -a http           # the runtime, and an adapter for package:http (or dart_io, dio)
dart run igata generate openapi.yaml -o lib/api  # the models, the operations and api.dart
```

Run `generate` again when the document changes; `dart run igata generate openapi.yaml -o lib/api --check` fails in CI when the generated files are stale.
Every command, option and `igata.yaml` key: [doc/cli.md](doc/cli.md).

## Call the API

```dart
import 'package:http/http.dart' as http;

import 'api/api.dart';
import 'api/http_fetch.dart';

final api = ApiClient(
  baseUrl: Uri.parse('https://api.example.com'),
  fetch: httpFetch(http.Client()),
);

Future<void> main() async {
  // One function per documented status, each given that status's typed body.
  final text = await api.getUser(id: 1).when(
    on200: (user) => user.name,
    on404: (e) => e.message,
    onUnexpected: (status) => 'status $status',
  );
  print(text);

  // Or just the 2xx data: throws for any other status.
  final user = await api.getUser(id: 1).dataOrThrow;
}
```

Requests, results, servers, streams, exceptions and tests: [doc/client.md](doc/client.md). Authentication, timeouts, cancellation, retries, logging and caching with each HTTP library: [doc/recipes.md](doc/recipes.md).

## Types

Each schema in `components.schemas` is a named Dart type (a class, a sealed class, an `enum` or a `typedef`) with its JSON codec, and a response body the type does not admit throws an exception that says where (`$.items[1].id: expected an integer, got a string`).
How each schema becomes a type, names and warnings: [doc/types.md](doc/types.md), and the exact rules of what it says in short: [doc/type-rules.md](doc/type-rules.md). The models as `freezed` or `equatable` classes (`-s freezed`): [doc/serializers.md](doc/serializers.md).
For a large document, `--only-used` declares only the types its operations reach: [doc/cli.md](doc/cli.md#generate).

## Not supported

- Runtime validation: `pattern`, lengths, ranges and `format` are not checked; doc comments note all but `format`.
- `security` and `securitySchemes`: add credentials in your `IgataHttpFetch` ([recipes](doc/recipes.md)).
- Webhooks, callbacks and `links`; `$ref`s fetched over the network; Swagger 2.0.
- Pathological inputs: looping `$ref`s outside schemas, schemas nested or referring one to the next hundreds of levels deep, or exponential expansion may crash or not finish.

## License

[MIT](LICENSE)
