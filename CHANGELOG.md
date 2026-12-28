## Unreleased

Generated operations can call functions the runtime of 0.2.3 lacks: after `generate`, write the runtime again with `igata init --force` (and `--adapter` for an adapter).

Models:

- **Breaking**: `models.igata.dart` has only the types the operations use, not every schema in `components.schemas`.
- **Breaking**: an inline `enum` is one type wherever its schema is reached: `JobStatus`, and no `DetailStatus` for a `Detail` that inherits it.
- **Breaking**: a union of members of kinds apart is one declaration for `oneOf` and `anyOf` in any order: `TeamOrString`, and no `StringOrTeam`.
- **Breaking**: schemas met more than once, or in another order, make one class or union, where there were copies alike but for their names.
- **Breaking**: a named schema keeps its name where its `oneOf` or `anyOf` is left with one member, and a type that is left out takes no name, so fewer types are numbered (`AccountSettings2`).
- **Breaking**: types that differ by view are named after the one received: `LoginDevice` and `LoginDeviceInput`, where the one sent was `LoginInputDevice`.
- **Breaking**: a schema named `IgataT` or `IgataR` is numbered, as the generated type parameters have these names.
- **Breaking**: a `$ref` beside keywords that add nothing is the type it refers to, also where that schema's `if` or `not` is ignored.
- **Breaking**: keywords beside a `$ref`, or in an `allOf` with one, are no longer lost where they take `null` out of a property, fix a tuple's length, admit only the empty list or keep other keys.
- **Breaking**: an `if` / `then` / `else` is read in more schemas: without `type`, in an `else`, beside an `unevaluatedProperties: false`, and where only a part of it has no Dart type, which alone is ignored.
- **Breaking**: a key that only an `if` / `then` / `else` or `dependentSchemas` not read into the type declares is a field, an `IgataOmittable<Object?>`. Decoding dropped it.
- **Breaking**: a value, `null` or a kind of value that two `oneOf` members admit is in neither, wherever the `oneOf` is used and beside other unions too.
- **Breaking**: a union member that admits no value is no variant.
- **Breaking**: a `oneOf` or `anyOf` reached through two `allOf` members is met member by member, without variants of two members at once.
- **Breaking**: union members that refer to a `typedef` are compared as the type it names, so more unions are one type.
- **Breaking**: two schemas an `anyOf` refers to are both its members, also where their classes are the same.
- **Breaking**: unions with a list of strings and with a list of strings or `null` are two types. The second did not decode a `null` in its list.
- **Breaking**: the variant of a union that holds a schema that admits `null` and has the union inside it holds it without `null`.
- **Breaking**: a `not` that rejects the integers of the numbers leaves out the other kinds it rejects.
- **Breaking**: in 3.0, the `not` of a schema an `allOf` member refers to is read with what the schema admits, as in 3.1.
- **Breaking**: listed values that a `propertyNames`, or the lengths a `not` or `if` leaves, reject are left out.
- **Breaking**: `contains`, `minContains` and `maxContains` say nothing of an array's type and are ignored with one warning, as is an `unevaluatedItems` beside a `contains`.
- **Breaking**: a listed fraction whose `title` has no ASCII letter or digit is named after its value: `$1_5`, not `$15`.
- An `enum` of a number Dart writes with an exponent, or of a fraction in a union, compiles.
- `IgataOmittable` has `valueOrNull`: its value, or `null` where the property is left out.
- `toJson` writes no entry of `additionalProperties` under a key a property declares.
- A union fails to decode as the member its `discriminator` names, or the one member of the value's kind, does: `$.shape.radius: expected a number, got a string`.
- A `discriminator` value that selects a member left out selects the one that holds its values.
- Decoding a union inside its own members no longer takes twice the time for each level.
- A union named after its members has no doc comment or `@Deprecated` of the first schema that uses it, and a class notes only the constraints that every member it stands for states.

Operations and runtime:

- **Breaking**: the `data` of a response whose media types are of different types is a sealed class with a variant for each. It was an `Object?`.
- **Breaking**: a multipart response with binary content that several operations refer to is one class, named after the first of them.
- **Breaking**: media types of a request body whose types are one but for a `typedef` are one body or variant.
- **Breaking**: an object field of an `application/x-www-form-urlencoded` body is sent and read as its JSON, unless its `encoding` states a style.
- **Breaking**: an item of a multipart array (3.2) that is a file or another value has a variant for the file. It was a `String`.
- **Breaking**: a `Set-Cookie` response header is read as its values, not split at the commas of their dates; the `http` adapter needs `http` 1.2.0 or later.
- **Breaking**: `IgataRawRequest.copyWith` takes `null` for `body`, `bodyStream` and `context`, which is then none.
- **Breaking**: an event sent with a line break in its `event`, `id` or `retry` ends the body with an `ArgumentError`.
- **Breaking**: what follows a `#` in a path key is not sent.
- A response of several media types without a `content-type` is read as the first of them.
- A `null` body of several media types decodes to the first variant that admits it.
- Fields of a multipart or form response that may be `null` are read as others are.
- Cancelling a response's stream closes the response at once, also with `dioFetch`.
- A long part of a multipart response with an `itemSchema` is read in the time its length takes, an empty response has no items, and one without a boundary is closed.
- An `IgataBinaryContent` with a line break in its `contentType` throws `ArgumentError` as a part, and an empty `contentType` does as a body of `*/*`.
- `ioFetch` closes the connection of a request whose headers `dart:io` cannot send.
- `withContext(const Object())` passes that object.

`generate` and `init`:

- **Breaking**: a `name` in `igata.yaml` that is no Dart type name in PascalCase is an error at its line (exit code 78), and `generate`, the library function, throws `ArgumentError` for one.
- An empty `--client` is a usage error, and its URI is escaped in `api.dart`.
- Schemas and multipart fields that reach themselves without a class between no longer end `generate` with an internal error (exit code 70).
- `generate` no longer takes minutes for a `oneOf` of many objects, nested `else`s, or objects that share bases in `allOf`.
- Relative `$id`s of several segments are resolved, and `$id`s that refer to each other end.
- In 3.0, a `type` that is a list is ignored beside a `$ref`, as other keywords are. It was an error.
- Warnings and notes are listed in document order.
- `wrote <path>` is printed as each file is written.
- On Windows, a message names another file by its path there.

Documentation:

- The exact typing rules are in `doc/type-rules.md`; `doc/types.md` says what most documents need.
- `doc/recipes.md`: with `withAuth`, requests that get a 401 together share one refresh, and `cached` no longer waits for itself.

## 0.2.3

- The README is shorter: what igata does, how to install it and call an API, with links to `doc/` for the rest. The details it dropped were already in `doc/`.
- `doc/client.md` and `doc/types.md` put what most readers look for first: the client, results, servers, exceptions and tests before how requests and responses go over the wire; schemas, properties, unions, decoding and views before names and each keyword's rules. No rule changed.

## 0.2.2

- README and `doc/types.md` say that in 3.1 and 3.2 a `readOnly` or `writeOnly` property the object requires is kept in both views, so it alone makes no second type (`PetInput`), as the output already did. They said any such property made one.

## 0.2.1

- The README's header image has igata's alt text, `igata: operations as values`; it had kanagata's. Its codecov badge, which showed no coverage, is gone.

## 0.2.0

- **Breaking**: a multipart response is read as its parts, into its schema's type: each part by the type of its field or position, its binary parts `Uint8List`, its text in its `charset`, its bytes decoded from its `content-transfer-encoding`; in 3.2, a `multipart/form-data` field in the `style` its Encoding Object states, and a `multipart/form-data` array by position. It was the body's text.
- **Breaking**: an `application/x-www-form-urlencoded` response is read as its fields, into its schema's type, in `form` style or, in 3.2, the style its Encoding Object states. It was the body's text.
- A `multipart/form-data` request body that is an array (3.2) is sent, each part named by the `Content-Disposition` header of its `prefixEncoding` or `itemEncoding`. It was an error.
- **Breaking**: a multipart body with an `itemSchema` (3.2) is a `Stream` of its parts, read as they arrive or sent as they come. It was read as other multipart bodies are.
- **Breaking**: a `text/event-stream` request body is a `Stream` of events (`IgataServerSentEvent`, or its `itemSchema`'s type), sent as the HTML standard reads them. It was a `String`.
- The headers an Encoding Object states for the parts of a multipart body (`headers`) are sent and read: fields of the operation sent with the parts they apply to (`Content-Disposition` in place of the part's, `Content-Transfer-Encoding` encoding its content), getters of the result in 3.2, and in a body with an `itemSchema` fields of each item's record. They were ignored.
- `IgataPartHeader`, a type the runtime declares: a header of a multipart body's parts.
- **Breaking**: the types the runtime and the generated code declare are named with `Igata`, so a schema keeps its name where it was numbered: `ApiOperation`, `QueryOperation`, `MutationOperation`, `HttpFetch`, `RawRequest`, `RawResponse`, `BinaryContent`, `MultipartPart`, `ServerSentEvent`, `ResponseBodyException`, `ResponseHeaderException`, `PathParameterError`, `Omittable`, `Omitted` and `Present` are `IgataOperation`, `IgataQueryOperation`, `IgataMutationOperation`, `IgataHttpFetch`, `IgataRawRequest`, `IgataRawResponse`, `IgataBinaryContent`, `IgataMultipartPart`, `IgataServerSentEvent`, `IgataResponseBodyException`, `IgataResponseHeaderException`, `IgataPathParameterError`, `IgataOmittable`, `IgataOmitted` and `IgataPresent`; `ApiResult`, `ApiDataResult`, `ApiOtherResult` and `ApiStatusException` are `IgataResult`, `IgataDataResult`, `IgataOtherResult` and `IgataStatusException`. A schema named `BinaryContent` was `BinaryContent2`; it is `BinaryContent`.
- A result has `when`, which takes a required function per variant (`on200`, `on2XX`, `onDefault`, `onUnexpected`), each given its variant's status where it is not one code (a range, `default`, Unexpected) and its `data`, typed, where it has data, and returns what the variant's function returns. It handles every status without naming the variants' types, and a status the document gains stops a call that leaves it out from compiling. `maybeWhen` takes the same functions, optional, and a required `orElse`, given the result, for the variants without one. Both are on the result's `Future` too, by an extension each operation has (`GetPetResultFuture`): `await api.getPet(id: 1).when(…)`.
- **Breaking**: a response header named `When` is `when2`, and one named `Maybe-When` `maybeWhen2`, as `when` and `maybeWhen` are members of its variant.
- The package no longer declares a pub workspace, whose member `test_fixtures/roundtrip_e2e` the published archive leaves out: `dart pub global activate igata` and `dart pub unpack igata` failed with "No workspace packages matching".

## 0.1.0

- An example, `example/igata_example.dart`: a client generated with `generate`, the library function.

## 0.0.1

- First release: `igata generate` (with `--check` for CI) and `init` for OpenAPI 3.0, 3.1 and 3.2 documents in JSON or YAML.
- Models as plain Dart, freezed or equatable classes, over one JSON codec that decodes what each schema accepts and says where a value does not fit.
- Operations as values, each with a sealed result: a variant per documented status, every one but the documented 2xx also an `<Operation>ResultOther`, and `dataOrThrow` and `dataOrNull` on the result and on its `Future`.
- A client per document, `ApiClient`, that sends its operations and no other's through one `HttpFetch` function, with `withHeaders`, `withContext`, `withFetch` and `withSend` for one request or for good, and `ApiClient.fake` for tests; `igata init` writes the runtime and an adapter for `dart:io`, `package:http` or `package:dio` into the project as its own source.
- Streamed responses (`text/event-stream`, JSON Lines, JSON text sequences) as `Stream`s of their items.
