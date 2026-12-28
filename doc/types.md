# Generated types

- Every schema in `components.schemas` that an operation uses is a named declaration in `models.igata.dart`. An object is a class, a `oneOf` / `anyOf` a sealed class, a list of values an `enum`, and any other schema a `typedef` (`typedef Tags = List<String>;`). Where the `typedef` would refer to itself, it is a class that holds its value instead (see [Cycles](type-rules.md#cycles)).
- A type that no operation's parameters, bodies, responses or headers reach, by themselves or through another type, is not declared: one that only `webhooks` or `callbacks` refer to, or a union none refers to, though one refers to its variant.
  - The schemas in `components.schemas` that a parameter, header or body gives for what the operation takes or gives as text, bytes or a stream of untyped items are declared, for you to encode and decode it with: `Chunk`, where `text/event-stream` has `schema: { $ref: Chunk }`, and `Filter`, where a parameter's `content` has it. A `contentSchema` is not read.
  - Of a schema with two views (`Account` and `AccountInput`, see [Read and write views](#read-and-write-views)), only the view that is used is declared.
  - The schemas that are not declared are read all the same: they take their names (`User2`, where a `User` before it is not used), and their errors, warnings and notes are reported.
- An operation's parameters, bodies and responses are typed by their schemas, with declarations of their own where they need one (see [Names](#names)).
- Types follow what the schema accepts, as closely as Dart types say it, not another generator's output. The codec is written with them: decoding accepts every value the schema accepts that the Dart type holds. It rejects a value only where the Dart type has none for it, saying where (see [Decoding](#decoding)).
- What Dart types cannot say is left out of the type, which then admits more than the schema:
  - value constraints, without a warning, as they are validation; the doc comment notes them instead (see [Values](type-rules.md#values) and [Doc comments](type-rules.md#doc-comments));
  - keywords that decide which kinds of values there are, with a warning (see [Warnings and notes](#warnings-and-notes)).
- A schema with a property that a request leaves out (`readOnly`) or a response does (`writeOnly`) gets a second declaration for what is sent to the API, `PetInput`; in 3.1 and 3.2 a required one is left out of neither (see [Read and write views](#read-and-write-views)).
- `title`, `description`, `default` and value constraints (`maxLength`, `minimum`, …) become doc comments. `deprecated: true` becomes `@Deprecated('deprecated by the API description')` (see [Doc comments](type-rules.md#doc-comments)).
- The operations of `webhooks` (3.1, 3.2) and of `callbacks`, which the API sends, are not read.
- The fields OpenAPI 3.2 adds (`$self`, `query`, `additionalOperations`, `in: querystring`, a `$ref` as a media type, `itemSchema`) are read in 3.2 documents only. `itemSchema` types the items of a stream (see [Streams](type-rules.md#streams)).

This page says what most documents need. [Typing rules](type-rules.md) has the exact rules of what it says in short, and holds where the two differ.

## Schemas

In a 3.0 document, the keywords 3.0 does not define (`const`, `prefixItems`, `if` / `then` / `else`, `unevaluatedProperties`, …) say nothing, without a warning, and a `type` that is a list is an error (see [the rules of schemas](type-rules.md#schemas)). What the table marks (3.1, 3.2) does not apply to it; a mark is of what is before it, up to a `;`.

| Schema | Dart |
| --- | --- |
| `{}`; in 3.1 and 3.2, `true` and a value that is not a schema (`5`, `"x"`, `[]`) | `Object?` |
| `false` (3.1, 3.2), keywords that admit no value | `Never` (a class with a required `Never` field cannot be made, and never decodes) |
| `type: string` | `String`; `format` is an annotation, so `date-time` and `uuid` are `String` too |
| `type: integer` | `int` (`format: int64` too; see [Numbers](type-rules.md#numbers)) |
| `type: number` | `num`; `format: float` or `double` is `double` (see [Numbers](type-rules.md#numbers)) |
| `type: boolean` | `bool` |
| `type: [T, "null"]` (3.1, 3.2); `nullable: true` (3.0, see [below](#nullable-30)) | `T?` |
| `type` of several kinds, `[string, integer]` (3.1, 3.2) | a sealed class with a variant per kind; `[integer, number]` is `num`, and all of object, array, string, number and boolean `Object` (`Object?` with `"null"`), where nothing a Dart type can say is said of them (`minLength` is not, `items` is) |
| `enum`; `const` (3.1, 3.2) | an `enum` whose values hold the JSON value as `json`; `null` among them makes the type nullable; `true` and `false` together are `bool` (see [Values](type-rules.md#values)) |
| an object with properties | a class: one field per property (see [Properties](#properties)); with `additionalProperties: V` too, a field `Map<String, V> additionalProperties` of the other keys |
| an object without properties | `Map<String, Object?>`; `Map<String, V>` with `additionalProperties: V`, `Map<String, Never>` with `false` (see [Objects and maps](type-rules.md#objects-and-maps)) |
| `items` | `List<T>` |
| `prefixItems` of one length (`items: false`, `minItems` as long) (3.1, 3.2) | a class of the items: `Pair(String item1, int item2)` (see [Arrays](type-rules.md#arrays)) |
| `prefixItems` of several lengths (3.1, 3.2) | `List<T>` where one position's type holds every other's, or else `List<Object?>`, with a note |
| `oneOf`, `anyOf` | a sealed class, or the one type left; `Never` where a `oneOf` leaves none (see [Unions](#unions)) |
| `allOf`, and keywords next to each other | one type that meets them all: properties of every part, a property's types met, required where one part requires it; parts that contradict each other are `Never`, without a warning (see [the rules of schemas](type-rules.md#schemas)) |
| `$ref` | the declaration of the schema it reaches (see [`$ref`](type-rules.md#ref)) |
| `not`; `if` / `then` / `else`, `unevaluatedProperties`, `unevaluatedItems` (3.1, 3.2) | read where a Dart type says what they leave, or else ignored, mostly with a warning or a note. A key that only an ignored `if` / `then` / `else` declares can be a field all the same, an `IgataOmittable<Object?>` (see [their rules](type-rules.md#not-if--then--else-unevaluated)) |
| `format: binary` (3.0, or with `--binary-format`); `contentEncoding: binary`, a binary `contentMediaType` (3.1, 3.2) | `String` in JSON; `IgataBinaryContent` as a request body or its multipart part, `Uint8List` as a response body or its multipart part (see [Binary schemas](#binary-schemas)) |

Without `type`, a keyword of one kind asks only of values of that kind, as JSON Schema says: `{ properties: { a: { type: string } } }` admits a list or a string too, and is a sealed class of them all. With `type: object` beside it, it is a class (see [the rules of schemas](type-rules.md#schemas)).

## Properties

| `required` | admits `null` | Field | Decoding | Encoding |
| --- | --- | --- | --- | --- |
| yes | no | `T`, a `required` argument | the key must be there, with a `T` | always written |
| yes | yes | `T?`, a `required` argument | the key must be there, with `null` or a `T` | always written, `null` too |
| no | no | `T?` | a missing key is `null`; an explicit `null` is rejected | left out when `null` |
| no | yes | `IgataOmittable<T?>`, default `IgataOmitted()` | a missing key is `IgataOmitted()`, `null` is `IgataPresent(null)`, a value `IgataPresent(value)` | left out when `IgataOmitted()` |

- `IgataOmittable<T>` is a sealed class of `IgataOmitted<T>()` and `IgataPresent<T>(value)`, declared in the models. It tells a missing key from `null` both ways, in every class (requests and responses). Its `valueOrNull` is the value, and `null` for both: `pet.tag.valueOrNull`.
- A required property that has one value (`const`, or an `enum` of one value, not `null`) is a getter of its type (`String`, `int`, `num`, `bool`, or `Object` for an array or object) returning it, with no constructor argument. Decoding checks that the JSON has that value, and encoding writes it.
- The keys no property declares are dropped when decoding, so they are not written back either. With `additionalProperties: V` or `true` (in 3.1 and 3.2, `patternProperties` or `unevaluatedProperties: V` too), they are kept in the field `Map<String, V> additionalProperties` (see [Objects and maps](type-rules.md#objects-and-maps)).
- `default` is an annotation: it is written in the doc comment, and does not make a property required or fill in a missing key.
- A class has `fromJson`, `toJson`, `copyWith`, `==` and `hashCode` (by field, lists and maps by content), and `toString`.
- An argument of `copyWith` that is left out keeps its field. One given replaces it:
  - a `T` field takes a `T` (`pet.copyWith(name: 'Mike')`);
  - a `T?` field takes an `IgataOmittable<T?>`: `IgataPresent(value)`, or `IgataPresent(null)` to set it to `null` (`pet.copyWith(id: const IgataPresent(null))`). `IgataOmitted()`, its default, keeps the field;
  - an `IgataOmittable<T?>` field takes one, `IgataOmitted()` to leave its key out (`pet.copyWith(tag: const IgataOmitted())`);
  - `additionalProperties` takes a map, in place of all its entries.

  Under `freezed` it is freezed's (see [serializers](serializers.md)).

The order of the fields, and keys only `required` lists: [the rules of properties](type-rules.md#properties).

## Unions

- `oneOf`, `anyOf` and `type` of several kinds are a sealed class, `Pet`, with a variant per member, in the members' order (for a `type`: object, array, string, number, boolean, whatever its order). A `switch` over it is checked for exhaustiveness. Members that only list values are one `enum` of them all.
- A member that is a named object schema implements the union, with no wrapper: `final class Cat implements Pet`. A member that is a primitive, a list or a map is a variant that holds it as `value`: `ScalarString('a')`.
- A member whose values another member's type holds is left out (`anyOf: [integer, number]` is `num`), and one member left is the type itself. A list whose items another list's hold is left out in an `anyOf` only, but beside `List<Object?>` in a `oneOf` too.
- A `oneOf` admits no value that two of its members admit, as JSON Schema says. `format` and other annotations tell no members apart. So a member whose every value others admit is left out, without a warning, where a Dart type says what those others do not admit (as of strings, numbers and most objects, but not of lists by their items). Where none is left, the type is `Never`:
  - `oneOf: [{ type: string, format: date }, { type: string, format: uuid }]` is `Never`, and with `{ type: integer }` as a third member, `int`;
  - so is a `oneOf` of two open objects whose properties are the same and optional;
  - of an object with an optional `name` and one with an optional `more` too, both open, the first is left, and decoding drops `more`.

  `anyOf` has none of this: the first is `String`. See [the rules of `oneOf`](type-rules.md#oneof).
- Decoding picks the variant by the JSON value's kind, then the `discriminator`, then the keys and fixed values of each, and tries those it cannot tell apart in turn.

Which members are variants, their names, and decoding step by step: [the rules of unions](type-rules.md#unions).

## Decoding

- Every class, union and `enum` has `fromJson(Object? json, [String path = r'$'])`, which takes what `jsonDecode` gives, and `toJson()`. Operations decode response bodies with them, and a body type that is a `List` or `Map` decodes item by item. `path` is where `json` is, for the message.
- A value the type does not hold throws `FormatException('<where>: expected <what>, got <kind>')`. The runtime wraps it in `IgataResponseBodyException` (in `IgataResponseHeaderException` for a response header).
  - `<where>` is a JSON path from `$`: `.key` for a property or map key (as it is), `[i]` for an array item: `$.items[1].id`.
  - `<kind>` is `null`, `a boolean`, `a number`, `a string`, `an array` or `an object`.
  - `<what>` is `a string`, `an integer`, `a number`, `a boolean`, `an array`, `an object`, `null`, `a value` (any but `null`), `no value` (an absent key, `Never`), `binary content` (an `IgataBinaryContent`, which only the Dart value given to `fromJson` is), `an array of <n> items` (a tuple's class), `one of "a", "b"` (an `enum`), the value of a fixed property (`"item"`), or `a value of <Union>`.
  - Listed values are written as JSON: `one of "say \"hi\"", {"a": 1}`.
- A required key that is missing is `<where>: missing required key <key>`, at the object.
- A union fails where the member its `discriminator` names does (`$.shape.radius: expected a number, got a string`), or else where its last candidate does (see [Decoding unions](type-rules.md#decoding-unions)). Where no variant takes the value, it fails at the union: `$.value: expected a value of Value, got a boolean`.
- Decoding checks what the Dart type holds: kinds, required and absent keys, listed and fixed values. It does not check `pattern`, lengths, ranges, `multipleOf`, `format`, `uniqueItems`, or the keys a closed object neither declares nor rules out.

## Read and write views

- A response's schemas are read as the API sends them: a `writeOnly` property is left out. A request's (parameters and body) are read as the API receives them: a `readOnly` property is left out.
- A named schema with a property a view leaves out, its own or one of a schema it refers to, has a declaration for each view, `Pet` and `PetInput`.
  - The second is made right after the first, so after the declarations the first made.
  - There are two also where nothing else tells them apart, as where a `oneOf` keeps the key out of the objects of the members that do not require it.
  - Otherwise there is one, as there is for one that admits no value (`Never`).
- In 3.0, a property left out of a view is left out of the whole schema it is in, whatever else lists it. `required` (next to it, next to its `$ref`, or in a member) does not bring it back, as OpenAPI 3.0 says `required` takes effect on the other side only.
- In 3.1 and 3.2, where `readOnly` and `writeOnly` are annotations, one the object requires is kept in both views, required, as every object has it whichever way it goes (OpenAPI 3.1 notes that an API may ignore a required `readOnly` property it receives). In a `oneOf` or `anyOf`, each member's objects are as that member requires.
- A `$ref` to a schema with such a property is the target's declaration for the view (`Pet` or `PetInput`). A reference whose other keywords add nothing in a view is the target's declaration there.

## `nullable` (3.0)

`nullable: true` adds `null` to the `type` next to it, as OpenAPI 3.0.3 says. So it takes no effect:

- without `type` (next to `properties` alone too);
- next to `$ref`, whose siblings 3.0 ignores;
- next to an `enum` that does not list `null`;
- where an `allOf` member does not admit `null`.

The `null` it adds to several `oneOf` members matches more than one, so it is in none.

Many documents mean "this schema or null" instead. `--loose-nullable` (`loose_nullable: true`) reads `nullable: true` that way, wherever it is: without `type`, next to `$ref`, next to `enum`.

## Media types

- Media types are of these kinds, compared without parameters and case:
  - JSON: `application/json`, `+json`, and the ranges `*/*` and `application/*`;
  - JSON Lines: `application/jsonl`, `application/x-ndjson`;
  - JSON text sequences: `application/json-seq`, `+json-seq`;
  - events: `text/event-stream`;
  - text: `text/*`, `application/xml`, `+xml`;
  - forms: `application/x-www-form-urlencoded` and `multipart/*`;
  - bytes: any other media type.
- A media type is read as HTTP writes one (`type/subtype`, then `; name=value` parameters), with `package:http_parser`. A `content` key, a `contentMediaType` (3.1, 3.2) or an item of an Encoding Object's `contentType` list that is not one is an error (`#/paths/~1r/post/requestBody/content/json: not a media type`).
- A JSON body is its schema's type (`Object?` without a schema), and a text body `String`. A bytes body is `IgataBinaryContent` in a request (bytes or a stream, see [client](client.md#binary-content)) and `Uint8List` in a response. A wildcard's body whose schema is binary is bytes.
- JSON Lines, JSON text sequences and events are a `Stream` of their items, whose type is that of `itemSchema` (3.2). Without one, whatever `schema` says, the items are `Object?`, and `IgataServerSentEvent` for events (see [Streams](type-rules.md#streams)).
- A form or multipart body is its schema's type, with the binary parts of a multipart body as bytes. A multipart body with an `itemSchema` (3.2) is a `Stream` of its parts (see [Streams](type-rules.md#streams), [Forms and multipart](type-rules.md#forms-and-multipart) and [Headers of parts](type-rules.md#headers-of-parts)).

### Binary schemas

- A schema is binary where it is of `format: binary` (3.0), of `contentEncoding: binary` (in any case, as MIME reads it: the bytes as they are), or has a binary `contentMediaType` and no other `contentEncoding` (`base64` is text).
- It is `IgataBinaryContent` as a request's bytes body or a multipart part, `Uint8List` as a response's bytes body or a multipart part, and `String` in JSON, a form or a parameter.
- In 3.0, which does not define them, `contentEncoding` and `contentMediaType` say nothing.
- In 3.1 and 3.2, which say bytes with them and that `format` has no effect on how content is encoded, `{ type: string, format: binary }` is `String`. Many 3.1 documents still say bytes with `format: binary`, and `--binary-format` (`binary_format: true`) reads them that way, as 3.0 does.

## Names

| In the document | In Dart |
| --- | --- |
| a schema `simple-user` | `SimpleUser` |
| a schema whose name is taken or reserved (`List`) | `List2` |
| the `role` of `User`, an inline `enum` or object | `UserRole` |
| the items of `Tags`, an inline `enum` or object | `TagsItem` |
| a property `user_id`, `ID`, `default` | `userId`, `id`, `default$` |
| an `enum` value `say "hi"`, `1`, `-1` | `sayHi`, `$1`, `minus1` |
| `operationId: getUser` | `getUser`, `GetUserOperation`, `GetUserResult` |
| `GET /users/{id}` without an `operationId` | `getUsersById` |
| the request body of `createItem`, declared inline | `CreateItemRequest` |
| the 200 response of `getReport`, declared inline | `GetReportResponse200` |

Reserved names, numbering and the order names are given in: [the rules of names](type-rules.md#names).

## Warnings and notes

A **warning** says a part of the document has a meaning the output does not. A **note** (`info`) says a part is typed wider than it says, needing no change. Each is at the keyword, once (though both views read it), in document order: those in `components.schemas` first, then the others, then those in other files, by their paths.

| Message | Where | Rules |
| --- | --- | --- |
| `not is ignored: Dart has no type for what it leaves out` | warning, at `not` | [`not`](type-rules.md#not) |
| `not is ignored for this value: Dart has no type that leaves it out` | warning, at the value in `not` | [`not`](type-rules.md#not) |
| `if / then / else is ignored: Dart has no type for a value that depends on another` | warning, at `if` | [`if`](type-rules.md#if--then--else) |
| `if / then / else: Dart has no type for the values if does not admit; else is read for every value` | warning, at `if` | [`if`](type-rules.md#if--then--else) |
| `contains is ignored: a Dart list does not say which items match` | warning, at `contains` | [`contains`](type-rules.md#contains) |
| `contains is ignored: Dart has no type for the items it does not admit` | warning, at `contains` | [`contains`](type-rules.md#contains) |
| `maxContains is ignored: a Dart list does not say how many items match` | warning, at `maxContains` | [`contains`](type-rules.md#contains) |
| `dependentRequired is ignored for this key: which keys are there makes more than 1000 cases` (or `dependentSchemas`) | note, at the key | [dependent keys](type-rules.md#dependentrequired-and-dependentschemas) |
| `maxProperties is ignored: which keys are there makes more than 1000 cases` (or `minProperties`) | note, at the keyword | [counts of keys](type-rules.md#minproperties-and-maxproperties) |
| `propertyNames is ignored: a Dart map is keyed by any string` | warning | [`propertyNames`](type-rules.md#propertynames) |
| `unevaluatedProperties is ignored: which keys are left to it depends on …` | warning | [`unevaluated*`](type-rules.md#unevaluatedproperties-and-unevaluateditems) |
| `unevaluatedItems is ignored: which items are left to it depends on …` | warning | [`unevaluated*`](type-rules.md#unevaluatedproperties-and-unevaluateditems) |
| `unevaluatedItems is ignored: which items are left to it makes more than 1000 cases` | note | [`unevaluated*`](type-rules.md#unevaluatedproperties-and-unevaluateditems) |
| `decoded as <Variant> only where <member> does not decode: the keys and values Dart checks do not tell them apart` | warning, at the later `oneOf` member (of an `if` / `then` / `else`, its `else`, or `if` without one) | [decoding unions](type-rules.md#decoding-unions) |
| `<value> is left out: no Dart int holds it` (or `number`, `value`) | warning, at the value | [numbers](type-rules.md#numbers) |
| `a list whose items differ by position is List<Object?> where its length varies` | note, at the array; at the schema of a `oneOf` / `anyOf` whose members are one such list | [arrays](type-rules.md#arrays) |
| `a map whose values differ by key is Map<String, Object?>` | note | [objects and maps](type-rules.md#objects-and-maps) |
| `named <name>, as <operation> is named <base>` | warning, at an operation | [names](type-rules.md#names) |
| `named <name>, as <schema> is named <base>` | warning, at a schema of `components.schemas` another one there takes the name of | [names](type-rules.md#names) |
| `OpenAPI 3.0 requires responses; none is typed` | warning, at an operation | [results](client.md#results) |
| `OpenAPI requires at least one response code in responses; none is typed` | warning | [results](client.md#results) |
| `a required request body on GET or HEAD is left out: a browser cannot send one` | warning, at `requestBody` | [headers and bodies](client.md#headers-and-bodies) |
| `<< merges mappings only in YAML 1.1; read as a key named <<` | warning, in YAML | [formats](cli.md#formats) |
