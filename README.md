# igata

![igata: operations as values](doc/header.svg)

[![pub package](https://img.shields.io/pub/v/igata.svg)](https://pub.dev/packages/igata)
[![GitHub license](https://img.shields.io/github/license/koji-1009/igata)](https://github.com/koji-1009/igata/blob/main/LICENSE)
[![CI](https://github.com/koji-1009/igata/actions/workflows/ci.yml/badge.svg)](https://github.com/koji-1009/igata/actions/workflows/ci.yml)

Typed Dart API clients from an OpenAPI 3.0 / 3.1 / 3.2 document (JSON or YAML).

- `igata generate` writes the schemas as Dart types with their JSON codec (`models.igata.dart`), one class per operation with a sealed result of one variant per status, handled by `when` with a function per status and its typed body (`operations.igata.dart`), and a barrel (`api.dart`).
- The operations run on `client.dart`, a runtime of one file that imports only `dart:` libraries: an `ApiClient` sends them through one `IgataHttpFetch` function, which any HTTP library can provide. `igata init` writes the runtime into your project, and an adapter over `dart:io`, `package:http` or `package:dio` if you ask.

## Quick start

```sh
dart pub add dev:igata
dart run igata init -o lib/api -a http
dart run igata generate openapi.yaml -o lib/api
```

```dart
import 'package:http/http.dart' as http;

import 'api/api.dart';
import 'api/http_fetch.dart';

final api = ApiClient(
  baseUrl: Uri.parse('https://api.example.com'),
  fetch: httpFetch(http.Client()),
);

Future<void> main() async {
  final text = await api.getUser(id: 1).when(
    on200: (user) => user.name, // user: User, the 200 body
    on404: (e) => e.message, // typed as the 404 body
    onUnexpected: (status) => 'status $status', // a status the document does not list
  );
  print(text);
  final user = await api.getUser(id: 1).dataOrThrow; // or dataOrNull
}
```

Run `generate` again whenever the document changes, and `igata generate --check` in CI to fail when the generated files are stale.

## Operations as values

igata generates code per operation, and keeps it to what Dart can check:

- Each operation is a class (`GetUserOperation`) whose fields are its parameters and body, with the request it makes (`toRawRequest`) and the result it reads (`decodeResponse`). Calling it is a method of the extension `ApiOperations` (`api.getUser(id: 1)`), or `api.send(GetUserOperation(id: 1))`.
- The result's `when` takes a required function per documented status, named after it (`on200`, `on404`, `on4XX`, `onDefault`, `onUnexpected`), each given that status's body, typed, and the status where it is not one code: `await api.getUser(id: 1).when(on200: (user) => …, on404: (e) => …, onUnexpected: (status) => …)`. No variant's type is named, and a status the document gains is a function more, so a call that leaves it out stops compiling. `maybeWhen` takes some of them and `orElse` for the rest: `await api.getUser(id: 1).maybeWhen(on404: (e) => …, orElse: (result) => …)`.
- The result is a sealed class with one variant per documented status, so a `switch` over it is checked for exhaustiveness, and each variant's `data` is typed as that status's body. Every variant but the documented 2xx ones is also a `GetUserResultOther`, to handle as one. HTTP error statuses never throw; `dataOrThrow` does, for any status but a documented 2xx, and `dataOrNull` is `null` there (it does not compile where the data is `void`, `Never` or `Null`). Both work on the `Future` too: `await api.getUser(id: 1).dataOrThrow`.
- The operations of one document share a sealed base type, `ApiSchema`, and a client, `ApiClient`: it sends them and no other document's, and `ApiClient.fake` answers them in tests through a `switch` that stops compiling when the document gains an operation.
- `withHeaders`, `withContext` (a dio `CancelToken`, a timeout for your `IgataHttpFetch`), `withFetch` and `withSend` (a retry of queries only, a cache) return a client that sends otherwise, for one request or for good.
- Operations compare by value, every argument (parameters, body, server), so an operation is the key of a cache or a request deduplication in memory (a Riverpod family's argument); its `toString` names the request without the host, headers or body (`GetUserOperation(GET /users/1?include=profile)`), for logs.
- Everything goes through one function, `Future<IgataRawResponse> Function(IgataRawRequest)`: authentication, retries and logging are a wrapper around it, in any HTTP library.

## Install

- The CLI needs Dart 3.13 or later. Its dependencies are `args`, `http_parser`, `io`, `path`, `stack_trace` and `yaml`, all by the Dart team; the generated code and the runtime import none of them.
- The generated code and the runtime need Dart 3.13 or later (the runtime's classes are declared with primary constructors), so the package they are in has language version 3.13 or later. They import no package but `freezed_annotation` under the freezed serializer and `equatable` under the equatable serializer, and no `dart:` library but `dart:async`, `dart:convert`, `dart:math` and `dart:typed_data`: the HTTP library is the adapter's, so the same client runs on the VM, in Flutter and on the web (where an `enum` integer past 2^53 does not compile; see [doc/types.md](doc/types.md#numbers)).
- A dev dependency (`dart pub add dev:igata`, then `dart run igata`) pins the version in `pubspec.lock`. `dart install igata` installs the CLI as a native executable instead.

## CLI

```sh
igata init -o lib/api -a dio                  # client.dart and dio_fetch.dart
igata generate openapi.yaml -o lib/api        # write the files
igata generate                                # input and output from igata.yaml
igata generate --check                        # CI: exit 1 if a generated file is stale
igata generate openapi.yaml -o lib/api -s freezed --name GitHub
```

- `generate` writes `api.dart`, `models.igata.dart` and `operations.igata.dart`, and `client.dart` when the output directory has none. Each file starts with `// Generated by igata X.Y.Z. Do not edit.` and `// dart format off`: the files are laid out by igata, so `--check` gives the same answer whatever formatter you run.
- `igata.yaml` holds the same options (`input`, `output`, `serializer`, `name`, `client`, `loose_nullable`, `binary_format`); command-line options win.
- Warnings name the parts of the document a Dart type cannot say, on stderr as `location: warning: message`, and do not fail the command.

Every option, `igata.yaml`, the exit codes and messages, and `generate` as a library function: [doc/cli.md](doc/cli.md).

## Client

```dart
ApiClient client(String token) {
  final send = httpFetch(http.Client());
  return ApiClient(
    baseUrl: ApiServers.server1(region: 'eu'),
    fetch: (request) => send(
      request.copyWith(
        // The request's own authorization (withHeaders) wins.
        headers: {'authorization': 'Bearer $token', ...request.headers},
      ),
    ),
  );
}

Future<void> rename(ApiClient api, String key) async {
  final pet = await api.getPet(id: 1).dataOrThrow; // throws IgataStatusException for a 404
  await api
      .withHeaders({'idempotency-key': key})
      .putPet(id: pet.id, body: PetInput(name: 'Tama', tag: const IgataPresent(null)));
}
```

- `ApiServers` has a function per server in the document, with its variables as named arguments.
- A response body the document's type does not admit throws `IgataResponseBodyException`, which says where: `$.items[1].id: expected an integer, got a string`.
- A `text/event-stream`, JSON Lines or JSON text sequence body, or a multipart one with an `itemSchema` (3.2), is a `Stream` of its items, read as they arrive or sent as they come: `IgataServerSentEvent`s, JSON values, parts, or the type of its `itemSchema` (3.2).
- The headers an Encoding Object states for the parts of a multipart body are fields of the operation, getters of the result (3.2), or, in a stream of parts, fields of each item.
- `igata init` writes the runtime as source you own, its first line naming the igata that wrote it: edit it as you like, and refresh it with `igata init --force` after upgrading igata.

Requests (URLs, parameter styles, bodies), responses, results, servers, exceptions, adapters and testing: [doc/client.md](doc/client.md). Authentication with a refresh, timeouts, cancellation, retries, logging and caching with `dart:io`, `package:http` and `package:dio`: [doc/recipes.md](doc/recipes.md).

## Generated types

- Every schema in `components.schemas` is a named Dart type: an object a class with `fromJson`, `toJson`, `copyWith`, `==`, `hashCode` and `toString`; `oneOf` / `anyOf` a sealed class, and so is a schema of several `type`s, or of none whose keywords say more of a kind than any value of it (`{ properties: { a: { type: string } } }`, which admits every value of the other kinds), and an object whose keys or values decide what else it has (`if` / `then` / `else`, `dependentRequired`, `dependentSchemas`) or which of its keys are there (`minProperties`, `maxProperties`), with a class for each case; `enum` / `const` an `enum`; any other schema a `typedef` (`typedef Tags = List<String>;`), or a class that holds its value where the `typedef` would refer to itself (`Nested` of `final List<Nested> value` for an array of itself).
- Types follow what the schema accepts, as closely as Dart types say it, not another generator's output. Decoding accepts every value the schema does that the Dart type holds (an `integer` written `1.0` too, as JSON Schema and OpenAPI 3.0.4 define integers by value), and rejects the others where the Dart type cannot hold them, saying where.
- Names come from the document: a schema's is its key in PascalCase (`simple-user` is `SimpleUser`). Types whose names would be the same are numbered in document order: `user` and then `User` are `User` and `User2`, with a warning for a schema numbered because another schema has its name (`named User2, as user is named User`), as a schema added before another that takes the same name renames it, and code written against the old name then means the new schema's type, or no longer compiles. Properties, parameters and operations are numbered too, so adding one can rename another (the order: [doc/types.md](doc/types.md#names)).
- An optional property that admits `null` is `IgataOmittable<T?>`, which tells a missing key (`IgataOmitted`) from `null` (`IgataPresent(null)`), both ways.
- A schema with a property that a request leaves out (`readOnly`) or a response does (`writeOnly`) gets a second type for what is sent to the API, `PetInput`. In 3.1 and 3.2 a property the object requires is left out of neither, so it alone makes no second type ([doc/types.md](doc/types.md#read-and-write-views)).
- In 3.0, `nullable: true` adds `null` to the `type` next to it, as OpenAPI 3.0.3 says; `--loose-nullable` reads it as "this schema or null", as many documents mean.
- In 3.1 and 3.2, bytes are `contentMediaType` / `contentEncoding`, and `format: binary` is a `String`, as OpenAPI 3.1 says; many 3.1 documents still mean bytes by it, and `--binary-format` reads them that way.
- `pattern`, lengths, ranges, `multipleOf`, `format` and `uniqueItems` are not checked, which would be validation: the doc comment notes them (but `format`); they leave out the `enum` / `const` values they reject, list the values where they fix them (`maxLength: 0`, a `pattern` of fixed text such as `^(asc|desc)$`, bounds of one number), and make `Never` of a schema they leave no value. Keywords that decide which values have a Dart type (`not`, `if` / `then` / `else`, `contains`, …) are read where a Dart type says what they mean, and otherwise ignored with a warning.

Every rule, with names, unions and their decoding, `$ref` resolution and media types: [doc/types.md](doc/types.md). The models as `freezed` or `equatable` classes: [doc/serializers.md](doc/serializers.md).

## Not supported

- Runtime validation (the decoders check only what the Dart types hold), middleware (wrap `IgataHttpFetch`).
- An operation's `security` and the document's `securitySchemes`, which are not read: add credentials in `IgataHttpFetch`. A response's `links`.
- Webhooks and callbacks, the requests the API sends, which are not read: igata makes a client, not a receiver.
- Fetching `$ref`s over the network; Swagger 2.0.
- Pathological inputs: looping `$ref`s outside schemas, nesting thousands of levels deep, or exponential expansion may crash or not finish.

## Development

```sh
dart pub get
dart test
dart analyze --fatal-infos
```

## License

[MIT](LICENSE)
