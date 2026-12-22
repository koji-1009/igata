## Unreleased

- A schema without `type` whose `items` or `additionalProperties` reach the schema itself (`children: { items: { $ref: Category } }` in `Category`), and a schema that admits `null` with a union inside it that has the schema as a member, are typed as others are. `generate` ended with an internal error (exit code 70). Where it did not, the variant that holds such a schema (`Dict: { type: [object, 'null'], additionalProperties: { anyOf: [{ type: string }, { $ref: Dict }] } }`) holds it without `null`: `DictValueDict.value` is a `Map<String, DictValue?>`, not a `Dict`, which admits `null`.
- A `oneOf` of many objects told apart by their required keys takes no longer than other schemas. With 3 required keys each, 8 members took 3 seconds and 9 took 45.
- An optional request body whose schema is a named one that admits `null` and is a `typedef` (`typedef Names = List<Name>?`) is encoded without a check for `null` that `dart analyze` reports.
- `fromJson` of a request body of several media types decodes `null`, where one of their schemas admits it, to the first variant that does. It threw `FormatException`, and its code had checks for `null` that `dart analyze` reports.
- A union whose `discriminator` names a member that does not decode the value fails as that member does (`$.shape.radius: expected a number, got a string`), where no other member decodes it. It said `$.shape: expected a value of Shape, got an object`. A union without one fails as the last member tried does, even where that is not its last one.
- A union reads the member its `discriminator` names once. It read it twice where the member failed, so a value 22 levels deep in members of its own union took 50 seconds to fail.
- A union with members that hold it under the same key (`Sum` and `Product`, each with `terms`, a list of `Expression`) no longer takes twice the time to decode for each level a value is deep. It decoded the values inside again for each member it tried: a value 18 levels deep took a second, whether the schema admits it or not.
- Where one member of a union takes objects, a string or another kind, a value of that kind that does not decode fails as that member does: `$.label: missing required key name`. It said `$.label: expected a value of Label, got an object`, as it still does for a key that member, a closed object, does not allow.
- A named schema keeps its name where a `oneOf` or `anyOf` is left with one member that is it or refers to it: `Owner: { anyOf: [{ $ref: Person }, …] }` is `typedef Owner = Person`, and the `AccountSettingsTheme` that the member of `Account` titled `Settings` refers to is `AccountSettingsTheme`. They were named `Owner` and `AccountTheme`, wherever they were used.
- The types made for the one member a `oneOf` or `anyOf` is left with are named after the schema everywhere. A class that a union inside it has as a member is `Tree`, where it was `Tree2` with `typedef Tree = Tree2`; an `enum` of a write view is `AccountInputMode`, where it was `AccountInput2Mode`; and variants, and unions named after their members, take the new names into theirs: `LookAccountCoverList` and `StringOrScreenTheme`, where they were `LookAccountSettingsCoverList` and `StringOrScreenMainTheme`.
- Two schemas that members of a union refer to are both its members where their classes are the same field for field, or their tuples item for item: `Twin: { anyOf: [{ $ref: TwinA }, { $ref: TwinB }] }` is `sealed class Twin` with `TwinA` and `TwinB`. Where the document has the union before them they were one class, `Twin`, and what else refers to `TwinB` did not compile.
- An inline member of an `anyOf` whose class is, field for field, that of a schema another member refers to is left out wherever it stands: `Author: { anyOf: [{ type: object, properties: { pen: … } }, { $ref: Writer }] }` is `typedef Author = Writer`. So is a tuple's, item for item, in a `oneOf` too. Before the `$ref` it stayed, as `AuthorObject1`. After it, it was left out, but a `$ref` to it, the union's write view and its multipart body still referred to its class, which was not declared.
- A union of a list of strings and one of a list of strings or `null`, with the same other members, are two types, `StringListOrPet` and `StringListOrPet2`. They were one, the first of them, so the second did not decode a list with a `null`.
- `toJson` writes no entry of `additionalProperties` under a key a property declares, as `fromJson` puts none there. It wrote the entry in place of the property's value.
- A field of an `application/x-www-form-urlencoded` body that is an object is sent as its JSON (`owner=%7B%22name%22%3A%22a%22%7D`), as OpenAPI 3.0.4, 3.1.1 and 3.2 say, but where its `encoding` states `style`, `explode` or `allowReserved`. So is one of a parameter of that media type, and a form response is read so. Its own fields were sent, and read, without its name (`name=a`).
- A multipart response with an `itemSchema` (3.2) is read in the time its length takes. Each part was read again from its start at every chunk of it: one of 16 MB in chunks of 64 KB took 4 seconds, and takes 0.1.
- Cancelling the stream of a response (`text/event-stream`, JSON Lines, JSON text sequences, a multipart response with an `itemSchema`) closes the response at once. While no item arrived, the `Future` of `cancel()` did not complete and the response stayed open until the next one. A multipart request body with an `itemSchema`, or with a part that is a stream sent in `base64` or `quoted-printable`, lets go of its stream at once too.
- `dioFetch` closes a response read as a stream once the stream is cancelled. dio does so for a `CancelToken` alone, so the response stayed open.
- A multipart response with an `itemSchema` whose `content-type` names no boundary is closed once its stream has ended with the exception; it stayed open. An empty one has no items, as `doc/client.md` says of an empty body; it was the exception.
- A `Set-Cookie` response header is read as its values, as OpenAPI 3.2 says: an item each for an array, a field each for an object with `explode: true`. They were split at the commas of their dates. `IgataRawResponse.header('set-cookie')` joins them with `\n`, not `, `, and `httpFetch` returns each by itself, which needs `http` 1.2.0 or later.
- `IgataRawRequest.copyWith` takes `null` for `body`, `bodyStream` and `context`, which is then none: `copyWith(body: bytes, bodyStream: null)` sends the bytes a wrapper read from the stream. A `null` kept the value there was, so the stream was sent in place of any `body`.
- `withContext(const Object())` passes that object, as any other context. It kept the context of an earlier `withContext`.
- An `IgataBinaryContent` whose `contentType` has a CR or LF throws `ArgumentError` as a multipart part, as another header of a part does. What followed the line break was sent as a header of its own.
- `ioFetch` closes the connection of a request with a header `dart:io` cannot send (a token with its line feed). It was left open, so a client with `maxConnectionsPerHost` waited for it forever.
- `name` in `igata.yaml` that is no Dart type name in PascalCase is an error at its line (exit code 78). It was a usage error of `--name` (64), and none where `--name` gave another. `generate`, the library function, takes the names the CLI takes, and throws `ArgumentError` for another (`api`, `My_Api`). It wrote any name as it is, which for `my api` did not compile.
- `generate` and `init` print `wrote <path>` as they write each file, so the files written before one that cannot be are named.
- An empty `--client` is a usage error (64), and of `generate`, the library function, an `ArgumentError`. It wrote `export '';`, which does not compile. The URI is escaped in `api.dart` as in the other files (`../it's/client.dart`).
- On Windows, a message about another file names it by its path there: `schemas\User.yaml#/properties/id`, and `D:\shared\User.yaml#/properties/id` on another drive. It put the names together with `/`, so the latter was `../../D:/shared/User.yaml`, which is no path.
- `doc/types.md` says what `copyWith` takes for a `T?` field: an `IgataOmittable<T?>`, so `IgataPresent(null)` sets it to `null`. It said the constructor alone could.
- `doc/recipes.md`: with `withAuth`, requests that get a 401 together share one refresh of the token, where each made its own; `cached` returns the result it waits for, where it waited for itself.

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
