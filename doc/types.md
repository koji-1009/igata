# Generated types

- Every schema in `components.schemas` is a named declaration in `models.igata.dart`. An object is a class, a `oneOf` / `anyOf` a sealed class, a list of values an `enum`, and any other schema a `typedef` (`typedef Tags = List<String>;`). Where the `typedef` would refer to itself, it is a class that holds its value instead (see [`$ref`](#ref)). With `--only-used`, those no operation reaches are not declared (see [`generate`](cli.md#generate)).
- An operation's parameters, bodies and responses are typed by their schemas, with declarations of their own where they need one (see [Names](#names)).
- Types follow what the schema accepts, as closely as Dart types say it, not another generator's output. The codec is written with them: decoding accepts every value the schema accepts that the Dart type holds. It rejects a value only where the Dart type has none for it, saying where (see [Decoding](#decoding)).
- What Dart types cannot say is left out of the type, which then admits more than the schema:
  - value constraints, without a warning, as they are validation; the doc comment notes them instead (see [Values](#values) and [Doc comments](#doc-comments));
  - keywords that decide which kinds of values there are, with a warning (see [Warnings and notes](#warnings-and-notes)).
- A schema with a property that a request leaves out (`readOnly`) or a response does (`writeOnly`) gets a second declaration for what is sent to the API, `PetInput`; in 3.1 and 3.2 a required one is left out of neither (see [Read and write views](#read-and-write-views)).
- `title`, `description`, `default` and value constraints (`maxLength`, `minimum`, …) become doc comments. `deprecated: true` becomes `@Deprecated('deprecated by the API description')` (see [Doc comments](#doc-comments)).
- The operations of `webhooks` (3.1, 3.2) and of `callbacks`, which the API sends, are not read.
- The fields OpenAPI 3.2 adds (`$self`, `query`, `additionalOperations`, `in: querystring`, a `$ref` as a media type, `itemSchema`) are read in 3.2 documents only. `itemSchema` types the items of a stream (see [Media types](#media-types)).

The sections after [Doc comments](#doc-comments) give each keyword's rules in detail.

## Schemas

In 3.1 and 3.2, a Schema Object is JSON Schema 2020-12.

A keyword that asks nothing of a value does not change which values a schema admits, wherever it is (in a `not`, an `if`, a `oneOf` member): an annotation (`title`, `format`, `x-…`), an identifier (`$id`, `$anchor`, `$defs`), `readOnly` and `writeOnly`, what content is (`contentMediaType`), and one igata does not know (`markdownDescription`).

A 3.0 Schema Object is the one OpenAPI 3.0 defines. The keywords it does not define (`const`, `if` / `then` / `else`, `prefixItems`, `contains`, `patternProperties`, `propertyNames`, `dependentRequired`, `dependentSchemas`, `unevaluatedProperties` / `unevaluatedItems`, `$id`, `$anchor`, `$defs`, `$dynamicRef`, …) say nothing in it, without a warning, as no keyword igata does not know does. It is a JSON object whose `type` is a string. These are errors where they are read:

- a boolean schema (`true`, `false`), and any other value that is not an object (`additionalProperties: true` is no schema but a boolean OpenAPI 3.0 allows there);
- a `type` that is not a string (`type: [string, "null"]`; 3.0 says null with `nullable`).

A `$schema` or `jsonSchemaDialect` that names another dialect than JSON Schema 2020-12 or the OAS dialect is an error.

| Schema | Dart |
| --- | --- |
| `{}`; in 3.1 and 3.2, `true` and a value that is not a schema (`5`, `"x"`, `[]`) | `Object?` |
| `false` (3.1, 3.2), keywords that admit no value | `Never` (a class with a required `Never` field cannot be made, and never decodes) |
| `type: string` | `String`; `format` is an annotation, so `date-time` and `uuid` are `String` too |
| `type: integer` | `int` (`format: int64` too) |
| `type: number` | `num`; `format: float` or `double` is `double` |
| `type: boolean` | `bool` |
| `type: [T, "null"]`, `nullable: true` (3.0, see [below](#nullable-30)) | `T?` |
| `type` of several kinds (`[string, integer]`) | a sealed class with a variant per kind; `[integer, number]` is `num` |
| `enum`, `const` | an `enum` whose values hold the JSON value as `json`; `null` among them makes the type nullable; `true` and `false` together are `bool` |
| an object with properties | a class: one field per property (see [Properties](#properties)) |
| an object without properties | `Map<String, Object?>`; `Map<String, V>` with `additionalProperties: V`, `Map<String, Never>` with `false` |
| `items` | `List<T>` |
| `prefixItems` of one length (`items: false`, `minItems` as long) | a class of the items: `Pair(String item1, int item2)` (see [Arrays](#arrays)) |
| `prefixItems` of several lengths | `List<T>` where one position's type holds every other's, or else `List<Object?>`, with a note |
| `oneOf`, `anyOf` | a sealed class (see [Unions](#unions)), or the one type left |
| `allOf`, and keywords next to each other | one type that meets them all: properties of every part, a property's types met, required where one part requires it; parts that contradict each other are `Never`, without a warning |
| `$ref` | the declaration of the schema it reaches (see [`$ref`](#ref)) |
| `format: binary` (3.0, or with `--binary-format`), `contentEncoding: binary`, a binary `contentMediaType` (3.1, 3.2) | `String` in JSON; `IgataBinaryContent` as a request body or its multipart part, `Uint8List` as a response body or its multipart part (see [Media types](#media-types)) |

- Without `type`, a keyword of one kind asks only of values of that kind, as JSON Schema says: a value of another kind passes it. `properties`, `required`, `additionalProperties`, `minProperties`, `propertyNames`, … ask of objects; `items`, `prefixItems`, `minItems`, `contains`, … of arrays; `minLength` and `pattern` of strings; `minimum` and `multipleOf` of numbers. So such a schema admits every value of the other kinds:
  - Where what it says of a kind is more than a Dart type of any such value says, it is a sealed class of one variant for each kind. `{ properties: { a: { type: string } } }` is a class with `String? a`, `List<Object?>`, `String`, `num`, `bool` or `null`; `{ required: [a], maxLength: 0 }` is a class or `List<Object?>`, `String`, `num`, `bool` or `null`.
  - Otherwise it is `Object?` (`{ minItems: 1 }`, `{ minLength: 1 }`, `{ patternProperties: { "^x-": { type: string } } }`).
  - Where no object passes the object keywords, the other kinds are left (`{ required: [a], maxProperties: 0 }` is `List<Object?>`, `String`, `num`, `bool` or `null`).
- Next to a `type`, the keywords of the kinds it does not name ask nothing: `{ type: string, allOf: [{ minItems: 1 }] }` is `String`. So do those of the schemas its `allOf` members and references reach: with `Sized: { minItems: 1 }`, `{ type: [array, object], properties: { flag: { type: boolean } }, $ref: Sized }` is a class or `List<Object?>`.
- Where several parts give a value the same schema, and nothing more, its class, union or `enum` is that schema's. So is that of a property an `allOf` member declares: with `Job: { type: object, properties: { status: { enum: [queued, done] } } }`, the `status` of a `Detail: { allOf: [{ $ref: Job }], … }` with more properties is a `JobStatus`. One of which that class states anything more, a `description` too, has a type of its own (`DetailStatus`). With `Report: { type: object, additionalProperties: { type: object, properties: { count: { type: integer } } } }`, `Totals: { allOf: [{ $ref: Report }], required: [total] }` and `Averages: { allOf: [{ $ref: Report }], required: [average] }`, each value of `Summary: { allOf: [{ $ref: Totals }, { $ref: Averages }] }` is a `ReportValue`.
- A `type` JSON Schema does not have (Swagger 2.0's `file`) says nothing: the schema admits what its other keywords say.
- `discriminator` does not change what a schema accepts (OpenAPI 3.0.4 / 3.1.1). It only tells decoding which member to try (see [Decoding unions](#decoding-unions)), and does not make a union of an `allOf` base.
- Beside `oneOf` or `anyOf`, a `discriminator` is an error, as OpenAPI requires otherwise, where:
  - it is not an object;
  - it has no `propertyName`, or one that is not a string;
  - its `mapping` is not an object of strings (a component schema's name or a URI reference) each reaching a schema;
  - (3.2) its `defaultMapping` is not such a string.
- A `oneOf` / `anyOf` next to object keywords is a union of one object each, every member with those keywords; a member of a kind the other parts rule out is left out. So is one that admits no value with them, as a key it requires has none, further inside too: where `Shape` is a `oneOf` of `Circle` and `Square`, told apart by the `const` of a required `kind`, `Round: { $ref: Shape, properties: { kind: { const: circle } } }` is `typedef Round = Circle`. A view that leaves the key out keeps the member.
- Several `oneOf` / `anyOf` that a schema meets (its own two, those of its `allOf` members) are a union of each member of one with each of the next. One that it meets more than once, as where two `allOf` members refer to it, is met member by member.

## Properties

| `required` | admits `null` | Field | Decoding | Encoding |
| --- | --- | --- | --- | --- |
| yes | no | `T`, a `required` argument | the key must be there, with a `T` | always written |
| yes | yes | `T?`, a `required` argument | the key must be there, with `null` or a `T` | always written, `null` too |
| no | no | `T?` | a missing key is `null`; an explicit `null` is rejected | left out when `null` |
| no | yes | `IgataOmittable<T?>`, default `IgataOmitted()` | a missing key is `IgataOmitted()`, `null` is `IgataPresent(null)`, a value `IgataPresent(value)` | left out when `IgataOmitted()` |

- `IgataOmittable<T>` is a sealed class of `IgataOmitted<T>()` and `IgataPresent<T>(value)`, declared in the models. It tells a missing key from `null` both ways, in every class (requests and responses). Its `valueOrNull` is the value, and `null` for both: `pet.tag.valueOrNull`.
- A required property that has one value (`const`, or an `enum` of one value, not `null`) is a getter of its type (`String`, `int`, `num`, `bool`, or `Object` for an array or object) returning it, with no constructor argument. Decoding checks that the JSON has that value, and encoding writes it.
- `default` is an annotation: it is written in the doc comment, and does not make a property required or fill in a missing key.
- A key in `required` that no property declares is a required field. Its type is the one its `patternProperties` or `additionalProperties` give it, or `Object?` (`null` and any value are values; a missing key is not), also where a pattern Dart cannot read may match it.
- Fields are in this order:
  1. the schema's own properties: those of `properties`, then the keys its `patternProperties` name, then those its `not` leaves values of;
  2. those of the schemas it applies (`allOf` members, `$ref` / `$dynamicRef` targets);
  3. those of the `oneOf` / `anyOf` member a variant has;
  4. those of the `if` and `then`, or `else`, of the variant it is (the schema's own, then its `allOf` members'), and of the dependent schemas it meets; then those that [ones not read into the type](#if--then--else) declare;
  5. the required keys no property declares.

  A union is last wherever it is in an `allOf`.
- A class has `fromJson`, `toJson`, `copyWith`, `==` and `hashCode` (by field, lists and maps by content), and `toString`.
- An argument of `copyWith` that is left out keeps its field. One given replaces it:
  - a `T` field takes a `T` (`pet.copyWith(name: 'Mike')`);
  - a `T?` field takes an `IgataOmittable<T?>`: `IgataPresent(value)`, or `IgataPresent(null)` to set it to `null` (`pet.copyWith(id: const IgataPresent(null))`). `IgataOmitted()`, its default, keeps the field;
  - an `IgataOmittable<T?>` field takes one, `IgataOmitted()` to leave its key out (`pet.copyWith(tag: const IgataOmitted())`);
  - `additionalProperties` takes a map, in place of all its entries.

  Under `freezed` it is freezed's (see [serializers](serializers.md)).

## Unions

- `oneOf`, `anyOf` and `type` of several kinds are a sealed class, `Pet`, with a variant per member, in the members' order. A `switch` over it is checked for exhaustiveness.
- These members are their own declaration, which implements the union (`final class Cat implements Pet`), with no wrapper:
  - a named object schema, or a named union or `enum` (but a union reached inside itself, see [Cycles](#cycles));
  - a tuple's class (see [Arrays](#arrays)). An inline member whose tuple's class is another member's, item for item, is that member.
- A union outside the named schemas that no type has in the end is not declared, and nothing implements it: that of a property of a member left out, or that of a multipart body written out with its [bytes](#binary-schemas).
- Any other member is a variant that holds the member's value as `value`, made with it as the one positional argument (`ScalarString('a')`).
- Variants that are a declaration of the member's own (a class, union or `enum`) are named after the union and the member's `title`, or else what it is; those that hold a value, after the union and the value's type, whatever the `title`, as members of one type are one:
  - `Object1`, `Object2`: by the position of the member in its `oneOf` or `anyOf`. This holds also where that is an `allOf` member's, and where a member of several kinds makes variants of other kinds before it: `type: [object, string], anyOf: [{ required: [b] }, { required: [a] }]` with no object requiring `b` is `String` and `Object2`. Of several `oneOf` or `anyOf` met, where one member is met with several of another, it is by the position of the variant in the union, those left out as another's counted.
  - `List`, `StringList`, `NumList`, `Map`, `StringMap`, `String`, `Num`, `Double`, `Int`, `Bool`, `Bytes` (a part's `IgataBinaryContent`), `Variant<N>`.
  - A `typedef`'s `$ref` is `<Union><Target>`.
  - A member that lists values is named by the kinds of the values left (`String`, `Int`, `Num`).
  - A word that starts with the union's name and goes on with another word or a digit is the variant's name alone: `JsonList` (a list of `Json`) in `Json`, `Pet2List` in `Pet`.
  - Names that would be the same are numbered.
- Members are compared as the types their `typedef`s name, also those of a list's items, a map's values and a class's fields: with `Text: { type: string }`, `anyOf: [{ $ref: Text }, { enum: [a, b] }]` is `Text`. A `typedef` of a list or map that holds the union itself, in its items, values or further inside, is a type of its own as a member, whichever the document has first (as the type of a class's field, it is the type it names): with `Tree: { type: array, items: { $ref: Node } }`, `Node: { anyOf: [{ type: string }, { $ref: Tree }, { type: array, items: { $ref: Node } }] }` has the variants `NodeString`, `NodeTree` and `NodeList`. So it does with a `Tree` that admits `null` too, of whose list `NodeTree` is.
- Members of the same Dart type are one: two `typedef`s of one type are that type (`String`), and one `typedef` twice is it.
- A member whose values another member's type holds is left out: `int` beside `num`, a string `enum` beside `String`, a list beside `List<Object?>`, a map or class beside `Map<String, Object?>` (`oneOf: [integer, number]` is `num`). In `anyOf`, so are a list whose items another list's hold, a tuple's class whose items another tuple's or a list's hold, and a class whose every value another class holds field by field, with the values of the other keys where it has them. But it stays, in a union without a `discriminator`, where a third member's class, [tried](#decoding-unions) between the two, would drop a key of its values: in `anyOf: [{ properties: { id } }, { $ref: Person }, { properties: { id, mail }, additionalProperties: false }]`, whose `Person` has both, the last keeps the `mail` that the first drops. Of two classes that are the same field for field, an inline member's is left out, before or after the other; those of two schemas the members refer to both stay. (In a multipart body, a member with binary content is written out, as an inline one.)
  - A schema the union is inside of, or one with a JSON Pointer into such a schema, is still being typed when the union is, where it is reached first. Its class is compared by its fields as it is once all of them are known, and so is a tuple with it, by its items: with `Item: { anyOf: [{ type: object, properties: { id: { type: string }, parent: { $ref: Item } } }, { $ref: Full }] }` and `Full: { type: object, properties: { id: { type: string }, parent: { $ref: Item }, data: {} } }`, `Item` is `typedef Item = Full`, whichever the document has first.
- One member left is the type itself (`Owner: { anyOf: [{ $ref: Person }, { $ref: Person }] }` is `typedef Owner = Person`), also where a member refers to the union (`anyOf: [{ $ref: Tree }, {}]` is `Object?` though `Tree` refers to it). But where that type would make a `typedef` refer to itself, the union is declared, with that one variant: `Chain: { anyOf: [{ type: array, items: { $ref: Chain } }, { type: array, items: { $ref: Chain }, minItems: 1 }] }` is `sealed class Chain` with `ChainList`.
- Members that only list values are one `enum` of them all.
- A union outside a named schema whose members are primitives or references, to named schemas or to lists or maps of them that a JSON Pointer reaches, with no `discriminator`, is named after them, `StringOrNum` (`PetListOrString`). One declaration serves every union of the same members. It has no doc comment and is not deprecated, as what one of them says is not so of the values of the others: that is noted at the field, parameter or response header that has the union (see [Doc comments](#doc-comments)). Where its members are of kinds apart (one number type at most), one member admits a value at most, so an `anyOf` of them is that `oneOf`, in any order: `oneOf: [{ $ref: Team }, { type: string }]` and `anyOf: [{ type: string }, { $ref: Team }]` are one, named and ordered as the first is.
- `type: [object, array, string, number, boolean]` variants come in that order; `oneOf` / `anyOf` ones in the members'. A member of several kinds is a variant of each, in that order, also one of every kind whose objects or arrays it says something of (a closed object, a required key, a `dependentRequired`): its kinds are not a union of their own in the union.
- An `anyOf` value that several members match decodes as the first of them in the order below; a property only another of them declares is not kept.
- The sides of an `if` / `then` / `else` (see [`not`, `if` / `then` / `else`, `unevaluated*`](#not-if--then--else-unevaluated)) and the classes `dependentRequired` and `dependentSchemas` make (see [Objects and maps](#objects-and-maps)) are variants as members are. A side or class that is a union of its own is a union that implements this one. They are named by the title of `then`, `else` or the dependent schemas they meet, else by what they are (`Object1`, `Object2`, by position).

### `oneOf`

- A value two `oneOf` members admit is in neither:
  - one both list, also where only one lists it and the other's keywords admit it (`{ type: string, enum: [a, b], oneOf: [{ maxLength: 1 }, { pattern: "^a" }] }` is `b`; `oneOf: [{ enum: [[1], x] }, { enum: [[1], y], minItems: 1 }]` is `x` and `y`), or only the schema around the `oneOf` or another union beside it does;
  - `{}`, where it is the one object of two members (closed to every key, or `maxProperties: 0`);
  - `true` or `false`, also out of a member of other kinds too: `oneOf: [{ type: [string, boolean] }, { const: true }]` is a `String` or an `enum` of `false`.
- A member that admits every value (`{}`, `true`, annotations alone, properties that admit any value) is in two with every value of another. So the `oneOf` admits what no other member admits, as `not` leaves it; of a member of `contains` alone, the arrays none of whose items it admits.
  - `{ type: object, properties: { a, b }, oneOf: [{ required: [a] }, {}] }` is a class without `a`.
  - `{ type: array, items: { type: [string, number] }, oneOf: [{ contains: { type: number } }, {}] }` is `List<String>`.
  - Two such members admit no value.
- A kind two members admit every value of is in neither, as a member without `type` admits every value of the kinds its keywords do not ask of: `oneOf: [{ required: [a] }, { required: [b] }]` admits no array, string, number, boolean or `null`, only objects. What a member asks in a `not`, an `if` or a `oneOf` of its own counts too: `{ required: [a], not: { type: string } }` admits every number, and no string. So it is with the values of one `$ref` beside which two members ask only keys, of each kind neither asks anything of: with `Rows: { type: [object, array], items: { type: string } }`, `oneOf: [{ $ref: Rows, required: [a] }, { $ref: Rows, required: [b] }]` admits no list.
- Any member is left out where other members admit each of its values, as a Dart type says what they do not admit (or a type for each of their properties and required keys: the objects whose `a` is no number, those whose `b` is no string). Its values are left out of the others where a Dart type says them; where none does, as in the arrays none of whose items `contains` admits, or the integers of the numbers, or where the member asks two things a value may each lack (a required `petType` and a boolean `meow`), the others keep them.
  - In `oneOf: [{ type: object, properties: { a }, additionalProperties: false }, { type: object, properties: { b: { type: string } } }]`, every object of the first has no `b`, so the second admits it too, and the type is the second's.
  - In `oneOf: [Cat, Dog, Lizard]`, where `Lizard` is an object of an optional string `petType` and `Cat` and `Dog` require one, `Lizard` admits every `Cat` and every `Dog`. These so match two members, and the type is `Lizard`, whatever the `discriminator` says.
- A member that asks only keys, some of which another asks too, is told from it by them instead: in `oneOf`, members that only add required keys to what they share exclude each other's keys. `{ properties: { a, b }, oneOf: [{ required: [a] }, { required: [b] }] }` is `ChoiceObject1`, with `a` required and `b` absent, and `ChoiceObject2`, with `b` required and `a` absent. A key that what they share requires tells none apart: `oneOf: [{ $ref: R, required: [id] }, { $ref: R, required: [k] }]` of an `R` that requires `k` is a class without `id`. One that no value is of, as it requires a key a closed object does not allow, excludes none. So they do beside an `anyOf` or another `oneOf`; and a member that requires, by what it is met with, a key it so lacks is left out. Only objects are told apart so: a value of another kind that one member alone admits stays, also where that member admits no object (`null` of `{ type: [object, 'null'], additionalProperties: false, oneOf: [{ required: [a] }, { type: object }] }`).

### Decoding unions

A union's `fromJson` picks its variant this way:

1. By the JSON value's kind (null, boolean, integer, number, string, array, object): where one variant takes that kind, it is that one, and its failure is the union's. Where that one is a closed object, an object with a key it does not allow is no variant's: `$.label: expected a value of Label, got an object`. A value that is not JSON, of a variant that takes none, is that variant: an `IgataBinaryContent` the variant of binary content (`Bytes`), a `Stream` the first variant whose `Stream` type it is (`Stream<Item>`, as Dart's `is` tells).
2. Among objects, by the `discriminator`'s property. Its value selects a member where it is in its `mapping` (naming the schema a member refers to, or an inline member by its URI, `#/components/schemas/Pet/oneOf/2`), or where it is the name of the schema a member refers to (`Cat` for `{ $ref: '#/components/schemas/Cat' }`, keywords beside the `$ref` or not). One that selects a member left out as another's type holds its values (see [Unions](#unions)) selects that other; one that selects a member left out as it admits no value, or as other members of its `oneOf` admit each of its values (see [`oneOf`](#oneof)), selects none. A name selects its schema:
   - in 3.1 and 3.2, unless `mapping` has that value, so `mapping: { Cat: Dog }` makes `Cat` select `Dog`;
   - in 3.0, where no value of `mapping` names `Cat`.

   Where the union is met with another (an `anyOf` beside it, an `allOf` of both), the value selects the variants made of that member: the first whose keys the object has (steps 3 and 4), or else the last. So it does where two members refer to one schema. Where both unions have a `discriminator`, that of the first is read.

   In 3.2 an object without the property, or with a value it does not list, is tried as the member `defaultMapping` names first, chosen among the variants made of it as above. A value it does not list goes on to the next steps. So does one whose member does not decode it, as the `discriminator` does not change what the schema accepts. Where no other member decodes it either, the failure of the member it is tried as first is the union's.
3. By a property every candidate fixes to its own value (`const`, an `enum` of one value).
4. By the keys each candidate requires, and those it cannot have (absent keys, the keys a closed object does not allow). A candidate that is a union itself has those all its members have. Where one of them takes another kind, or a variant holds the union (of a `typedef` of one), it has none, so the next step tries it after those that have some.
5. The candidates left are tried in turn, the most specific first (one whose values another holds before that one), then in document order. One that fails passes to the next, and the last one's failure is the union's, but where the `discriminator` named a member (step 2).

Variants tried in turn that both hold the union (`Sum` and `Product`, each with `terms`, a list of `Expression`) do not decode the values inside again at every level, so the time does not double with each level a value is deep.

Where two `oneOf` variants that take objects cannot be told apart by what decoding checks (kinds, required keys, the keys a closed object allows, absent keys, fixed values), the later one gets a warning: `decoded as ValueObject2 only where #/components/schemas/Value/oneOf/0 does not decode: the keys and values Dart checks do not tell them apart`. There is none where each has values of the `discriminator` that the other does not (or one has and `defaultMapping` names the other), nor in `anyOf`, which takes the first match anyway, nor for variants of listed values, nor in a union that is not declared (of a member left out).

## Decoding

- Every class, union and `enum` has `fromJson(Object? json, [String path = r'$'])`, which takes what `jsonDecode` gives, and `toJson()`. Operations decode response bodies with them, and a body type that is a `List` or `Map` decodes item by item. `path` is where `json` is, for the message.
- A value the type does not hold throws `FormatException('<where>: expected <what>, got <kind>')`. The runtime wraps it in `IgataResponseBodyException` (in `IgataResponseHeaderException` for a response header).
  - `<where>` is a JSON path from `$`: `.key` for a property or map key (as it is), `[i]` for an array item: `$.items[1].id`.
  - `<kind>` is `null`, `a boolean`, `a number`, `a string`, `an array` or `an object`.
  - `<what>` is `a string`, `an integer`, `a number`, `a boolean`, `an array`, `an object`, `null`, `a value` (any but `null`), `no value` (an absent key, `Never`), `binary content` (an `IgataBinaryContent`, which only the Dart value given to `fromJson` is), `an array of <n> items` (a tuple's class), `one of "a", "b"` (an `enum`), the value of a fixed property (`"item"`), or `a value of <Union>`.
  - Listed values are written as JSON: `one of "say \"hi\"", {"a": 1}`.
- A required key that is missing is `<where>: missing required key <key>`, at the object.
- A union fails where the member its `discriminator` names does (`$.shape.radius: expected a number, got a string`), or else where its last candidate does (see [Decoding unions](#decoding-unions)). Where no variant takes the value, it fails at the union: `$.value: expected a value of Value, got a boolean`.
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

### Streams

- JSON Lines, JSON text sequences and events, the sequential media types of OpenAPI 3.2, are a `Stream` of their items (see [client](client.md#streams)). It is `Stream<T>`, where `T` is the type of the media type's `itemSchema` (3.2), in the content's view. Without one, `T` is `Object?` for JSON Lines and JSON text sequences, and the runtime's `IgataServerSentEvent` for events.
- So is a multipart body with an `itemSchema` (3.2): its items are its parts, each typed as a multipart array's item is (binary content `IgataBinaryContent` sent, `Uint8List` received).
- Their `schema`, which describes the content whole, is read for its errors and warnings only, and so is the `itemSchema` of any other media type.

### Forms and multipart

- A request's form body is its schema's type (`Map<String, Object?>` without one), encoded by its `encoding`.
- A request's multipart body has fields of their schemas' types, binary ones `IgataBinaryContent` (`List<IgataBinaryContent>` for an array of them). So do each member of a multipart body that is a union, and the members of a part that is a union.
- Such a body, member or part with bytes in it is declared where it is: `CreateItemRequest`, `CreateItemRequestFile`, a member named as variants are (not after its members, as other unions of references are). This holds also where it is a `$ref`, whose declaration has `String` there. One without bytes is its schema's type.
- A multipart body that is an array (3.2), whose items are its parts, is its schema's type. Its binary items are `IgataBinaryContent`: `List<IgataBinaryContent>`, or a tuple's class with `IgataBinaryContent` items, declared where it is.
- A response's form body is its schema's type (`Map<String, Object?>` without one).
- A response's multipart body is its schema's type as a request's is, but its binary parts are `Uint8List` (`List<Uint8List>` for an array of them) where a request's are `IgataBinaryContent`. It is declared where it is too (`GetItemResponse200`), and read as [client](client.md#multipart-responses) says.

### Binary schemas

- A schema is binary where it is of `format: binary` (3.0), of `contentEncoding: binary` (in any case, as MIME reads it: the bytes as they are), or has a binary `contentMediaType` and no other `contentEncoding` (`base64` is text).
- It is `IgataBinaryContent` as a request's bytes body or a multipart part, `Uint8List` as a response's bytes body or a multipart part, and `String` in JSON, a form or a parameter.
- In 3.0, which does not define them, `contentEncoding` and `contentMediaType` say nothing.
- In 3.1 and 3.2, which say bytes with them and that `format` has no effect on how content is encoded, `{ type: string, format: binary }` is `String`. Many 3.1 documents still say bytes with `format: binary`, and `--binary-format` (`binary_format: true`) reads them that way, as 3.0 does.

### Headers of parts

- An Encoding Object of a multipart body may state headers for its parts (`headers`). In a response it does so in 3.2 only, as 3.0 and 3.1 apply Encoding Objects to requests only.
- Those headers are fields of the operation in a request, and getters of the result in a response (see [client](client.md#headers-of-parts)), but two: `Content-Type`, which OpenAPI ignores, and a `multipart/form-data` part's `Content-Disposition`, which names it.
  - They come after its parameters, body and `contentType`, or after its headers, in document order: by property, then by header.
  - Those of a form (`application/x-www-form-urlencoded`) are ignored, as OpenAPI says.
- Each is named, as a member is ([Names](#names)), after its part and its header:
  - `encoding`'s after the property (`files` and `X-Checksum`: `filesXChecksum`);
  - `prefixEncoding`'s after `part` and the position (`part0ContentLocation`);
  - `itemEncoding`'s after `items` (`itemsContentLocation`).
- A header's type is its `schema`'s, in the content's view, or its `content`'s as a response header's is (see [client](client.md#response-headers)). A request's `content` is the text the call passes, `String`, as a parameter's is.
- A field is that type, nullable but where the header is required, or a `List` of it where it has a value for each part (a property whose type is a list, or `itemEncoding` in a body that is an array). The field is nullable but where the call must pass it: where the header is required, and of the one body a required body is sent as.
- A getter is a `List` of that type for each part, nullable but where the header is required, or else that type, nullable.
- A multipart body with an `itemSchema` (3.2) has them in its items: a `Stream` of records of its value (`value`) and its headers. Each is named after its header (`contentRange`), of its type, nullable but where `itemEncoding` and every entry of `prefixEncoding` require it: `Stream<({Uint8List value, String contentRange, int? xPart})>`.
- Encoding Objects that state a header of one name (in any case) must read it alike (its type, `explode` and `content`); otherwise it is an error.

## Names

- **Types** are PascalCase from the schema's name (`simple-user` is `SimpleUser`). One that would start with a digit gets `$` (`$200Response`), and one without letters or digits is `$`.
  - A name that is taken or reserved gets the smallest number from 2 that frees it (`List2`, `User2`). The names free as they are are given first, in document order, so `User2` keeps its name beside `user` and `User`.
  - A type that is left out takes no name: with the member titled `Settings` of a union `Account` left out (see [Unions](#unions)), the type of a property `settings` of the one left is `AccountSettings`. A type inside it that something else refers to is named after it all the same, `AccountSettingsTheme`.
  - A schema of `components.schemas` numbered because another one there has its name is warned of, as adding a schema before it renames it (`named User3, as user is named User`). Other names are numbered without a warning.
- **Reserved** type names are:
  - the types the generated code names: `Object`, `String`, `List`, `Map`, `MapEntry`, `Never`, `Null`, `FormatException`, `Uint8List`, `Iterable`, `Future`, `FutureOr`, `Uri`, `Deprecated`, `Function`, `Record`, `Enum`, `StateError`, `Set`, `UnsupportedError`, `ArgumentError`, `Exception`, `StringBuffer`, `Type`, `Stream`, and the type parameters `IgataTResult` (the results' `when`), `IgataT` (`IgataOmittable` and the models' helpers) and `IgataR` (`ApiOperationBase`), so that a schema named `T` or `R` keeps its name;
  - the runtime's, each with the prefix `Igata`, so that a schema named `PartHeader` or `BinaryContent` keeps its name: `IgataClient`, `IgataSend`, `IgataOperation`, `IgataQueryOperation`, `IgataMutationOperation`, `IgataResult`, `IgataDataResult`, `IgataOtherResult`, `IgataStatusException`, `IgataResponseBodyException`, `IgataResponseHeaderException`, `IgataPathParameterError`, `IgataRawRequest`, `IgataRawResponse`, `IgataHttpFetch`, `IgataMultipartPart`, `IgataPartHeader`, `IgataBinaryContent`, `IgataServerSentEvent`;
  - `IgataOmittable`, `IgataOmitted` and `IgataPresent`;
  - the API's own: `ApiSchema`, `ApiClient`, `ApiOperationBase`, `ApiServers` and `ApiOperations` for `--name Api`;
  - for `freezed`, the names its generated code declares or reads, and for `equatable`, the types its library exports (see [serializers](serializers.md#names)).
- **Order:** names are given in this order:
  1. the named schemas;
  2. the declarations made from them (`PetInput`, inline types);
  3. the operations' (`GetPetOperation`, `GetPetResult`, and `UploadAssetServers` for one with servers of its own);
  4. the results' variants: each result's in document order, then its others, `GetPetResultOther`, its `GetPetResultUnexpected`, and the extension on its `Future`, `GetPetResultFuture`;
  5. the inline types.
- **Declarations** are written in the order they are made:
  - The named schemas are made in document order, but one that another refers to is made where that one reaches it (`Order`, with a `User` field, comes before `User` wherever the document has it).
  - A class or union comes before the types made inside it, a `typedef` after the types it names, but before a `typedef` it names that is still being made, as where the two refer to each other.
  - The operations' inline types come last.
- **Inline declarations** are named after where they are, from the owner's Dart name:
  - a property's: `UserRole`;
  - an array's items: `TagsItem` (a reserved `List` is `List2`, its items `List2Item`); a `prefixItems` position, by its number from 1: `PairItem1`;
  - a union member's: by its `title`, or else by its kind and its number from 1 among the members (an object `PetObject1`, the items of a list `PetList2Item`), but those of the one member left (see [Unions](#unions)) as the schema's own: `AccountTheme` for the `theme` of `Account: { anyOf: [{ title: Settings, properties: { theme: … } }, …] }`;
  - an operation's request body: `CreateItemRequest`; its response: `GetReportResponse200` (`DeleteThingsResponseDefault`); the items of a stream: `WatchEventsResponse200Item`; a response header: `GetReportResponse200XMode`; a parameter: `ListOrgItemsFilter`; a body of several media types: `ReplaceItemBody`; a response's `data` of several types: `GetReportData200`. A schema that several operations share, as of a parameter in `components.parameters`, is one declaration, named after the first operation that has it.

  An inline class or union that differs by view is, in the write view, the read view's name with `Input` where the read view is declared: `LoginDeviceInput` for the `device` of `LoginInput`. One that is the same in both views, as an `enum` is, is one declaration, named after where the read view has it (`LoginSize`, `LoginMode`), or, where only the write view has it, as inside a `writeOnly` property, after where that does (`LoginInputMode`). These are named after where they are in the write view all the same:
  - a class, union or `enum` that several schemas make, as of a property two `allOf` members declare, or one of several that one schema makes, as the object of `type: [object, string]`: `LoginInputOwnerObject1`;
  - an operation's body, and what is in it, made before a response refers to it: `AddNoteRequest`, `AddNoteRequestBy`.
- **Members** (properties, parameters, response headers, server variables) are lowerCamelCase: `user_id` is `userId`, `ID` is `id`, `HTMLBody` is `htmlBody`, `+1` is `plus1`.
  - These get `$` (`default$`): a Dart word (`default`, `new`, `class`, …, and `dynamic`, `int`, `double`, `num`, `bool`, `await`, `yield`); a member every class has or the generated code declares (`hashCode`, `runtimeType`, `toString`, `noSuchMethod`, `toJson`, `fromJson`, `copyWith`); `identical`, which `==` calls; and `override`, which annotates the members.
  - Names that would be the same are numbered. So is a parameter named as a member of the operation's class (`server`, `body`, `contentType`, `method`, `pathSegments`, `queryParametersAll`, `toRawRequest`, `decodeResponse`, `readsStream`, `send`): `content_type` is `contentType2`. So is a response header named as a member of its result's variant (`status`, `response`, `data`, `dataOrThrow`, `dataOrNull`, `when`, `maybeWhen`): `Status` is `status2`.
- **Enum values** are named as members are, from the value: `say "hi"` is `sayHi`, `1` is `$1`, `-1` is `minus1`, `1.5` is `$1_5`, `true` is `true$`. A fraction Dart writes with an exponent is named with it: `0.0000001` (`1e-7`) is `$1eMinus7`, and among fractions `1.5e300` is `$1_5e300`. `-0.0` is `0.0`: among fractions, `$0_0`.
  - An object or array is `value` and its position (`value1`).
  - In a `oneOf` of values, a member that lists one value and has a `title` names it by the title.
  - A Dart word, `values`, `index`, `json`, `compareTo`, `hashCode`, `runtimeType`, `toString`, `noSuchMethod`, `toJson`, `fromJson` and `override` get `$`.
- **Operations** are named by `operationId`, in lowerCamelCase (`getUser`, with `GetUserOperation` and `GetUserResult`). Without one, or with an empty one, they are named by method and path: `GET /users/{id}` is `getUsersById`, `GET /orgs/{org}/repos/{repo}` is `getOrgsByOrgReposByRepo`.
  - A Dart word (as for members), or a member of the client the methods extend (`send`, `baseUrl`, `withFetch`, `withHeaders`, `withContext`, `withSend`, `hashCode`, `runtimeType`, `toString`, `noSuchMethod`), gets `$`: `send` is `send$`, with `SendOperation`.
  - An `operationId` two operations have is an error, an empty one too, as OpenAPI requires it to be unique among all operations the API describes. So is the `operationId` of an Operation Object reached through a Path Item that two paths share (a `$ref` or a YAML alias), which describes an operation under each.
  - Where two operations take the same name otherwise (`list_items` and `listItems`, `/user-groups` and `/user_groups`, a Path Item without `operationId` at two paths), the first by method, then by path, as written, keeps it. The others are numbered (`listItems2`), with a warning (`named listItems2, as GET /items is named listItems`).

## Doc comments

- A declaration's or field's doc comment is its `title`, an empty line, its `description`, an empty line, then `` Default: `<JSON>` `` for a `default` and a line for each value constraint it has (below).
- Each is written as the document writes it (Markdown, which `dart doc` reads as CommonMark), lines trimmed at their end, without the empty lines it ends with (a YAML block ends with a line break).
- A value that has backticks is written between more of them than it has in a row, inside spaces, as a CommonMark code span is.

### Value constraints

- The value constraints are noted in this order, each where the schema admits values of its kind:
  - numbers: `` Minimum: `0` ``, `` Exclusive minimum: `0` ``, `` Maximum: `100` ``, `` Exclusive maximum: `1` ``, `` Multiple of: `0.01` ``;
  - strings: `` Min length: `1` ``, `` Max length: `5000` ``, `` Pattern: `^[a-z]+$` `` (the pattern as it is, not as JSON);
  - arrays: `` Min items: `1` ``, `` Max items: `10` ``, `Unique items`;
  - objects: `` Min properties: `1` ``, `` Max properties: `5` ``.

  A number is written as Dart writes it (`0.5`, `1.0`, `1.7976931348623157e+308`). So `{ type: string, minimum: 1 }` notes nothing, nor `{ minItems: 1, allOf: [{ type: object }] }`, which admits objects alone.
- None is noted where the schema's values are listed, which meet them: by an `enum`, or `const` in 3.1 and 3.2, or the keywords that fix them (see [Values](#values)), of its own, of an `allOf` member or a `$ref` target, or of every `oneOf` / `anyOf` member that admits a value but `null`.
- Nor is a value JSON Schema does not define (a bound that is not a number, a count that is not a non-negative integer, a `multipleOf` that is not positive, `uniqueItems: false`), nor a number a `double` does not hold as it is (`1e400`).
- In 3.0, `minimum` beside `exclusiveMinimum: true` is `Exclusive minimum`, and `maximum` beside `exclusiveMaximum: true` `Exclusive maximum`.

### What a schema meets

- What a schema does not state of its title, description and default is, in this order:
  1. that of the first of its `allOf` members that does;
  2. that of the member of each `oneOf` / `anyOf` it meets (its own, or one an `allOf` member or a `$ref` target has) that alone admits a value but `null`; not where its type is the target's, with or without `null`, which the target documents (`{ $ref: Nick, type: string }` of `Nick: { anyOf: [{ type: string, description: … }, { type: "null" }] }`);
  3. that of its `then` or `else` that alone does;
  4. that of the first of its `dependentSchemas` whose key every object has, and which asks something of them, that does. Where the schema admits other values than objects and `null`, it is that of the class (or the union) of the objects.
- Its value constraints are its own and those of all these, which its values meet.
  - Of a keyword several state, the one that admits fewest values is noted: the greatest `minimum`, `exclusiveMinimum`, `minLength`, `minItems` and `minProperties`, the least `maximum`, `exclusiveMaximum`, `maxLength`, `maxItems` and `maxProperties`.
  - Each different `pattern` and `multipleOf` is noted, in that order, on a line of its own: `{ type: string, minLength: 1, allOf: [{ minLength: 3, pattern: "^a" }, { pattern: "b$" }] }` notes `` Min length: `3` ``, `` Pattern: `^a` `` and `` Pattern: `b$` ``.
- Where its type is the one made for one member (a class, a union or an `enum`), the types of the others left out (see [Unions](#unions)), that member's title, description and default are the schema's where it states none. Its value constraints are not, as the values of the others need not meet them.
- So of each field of a class made for a member that holds the values of members left out for it, in what is read or in what is sent, only the value constraints that these state of it too, as a property or by a pattern, `additionalProperties` or `unevaluatedProperties`, are noted: of a keyword, the one that admits most values, and each `pattern` and `multipleOf` they share. `anyOf: [{ type: object, properties: { a: { type: string } } }, { type: object, properties: { a: { type: string, minLength: 1 } } }]` notes nothing of `a`. A field that their objects cannot have (they are closed, or have `not: { required: [a] }`) notes its own. The class itself, where it is one variant of several, notes its constraints as a field does, and so do the classes made for the items of a tuple's and their fields. The class of a component that a member refers to notes that component's. One that is named after the union, as may be that of a schema in its `$defs` (`RecipientObject1`), is noted as one made for a member.
- A field that several of the schemas met declare (see [Properties](#properties)) is documented the same way: by the first of its declarations, in the order of its fields, that states each annotation, and by the value constraints of all of them. So is one that a `oneOf` or `anyOf` member written in the schema declares and the schema around it too: with `properties: { kind: { description: The kind., type: string } }` beside a `oneOf` whose first member has `properties: { kind: { type: string }, r: … }`, every class has "The kind." at `kind`.
- A `$ref` target's own annotations document the target's declaration, not what refers to it. So a member that is a `$ref`, to whose type the schema around it adds nothing, is documented as its target is.
- A union named after its members (`StringOrNum`, see [Unions](#unions)) has none of this, as it is the type of every union of them. A field, parameter or response header of one is documented as that of any other type is; what the schema of an item, of a map's value, of a body or at a `$ref` that names no schema (`#/components/schemas/Order/$defs/Id`) says is not noted, as that of a `String` is not.

### Parameters, deprecation and operations

- A parameter's doc comment is its `description`, then its `schema`'s `Default:` and value constraints (none for a parameter with `content`).
- `deprecated: true` on a schema, property, parameter or operation is `@Deprecated('deprecated by the API description')`. The generated files ignore `deprecated_member_use_from_same_package`, as they use those declarations themselves.
- An operation's doc comment is its `summary` and `description`, and its method and path (`` `GET /pets/{id}` ``). A result variant's is the response's `description` and the status (`` `200` ``).

## Objects and maps

- `additionalProperties: V` or `true` next to properties, and `patternProperties` (but those that name their keys, below), add a field `Map<String, V> additionalProperties` that holds the keys no property declares.
  - `V` is the type of the patterns and `additionalProperties` that holds the others', or else `Object?`, with a note.
  - So has a class of an open object with no property but absent keys (below): `{ type: object, not: { required: [a] } }` keeps every key but `a`, as the map it is without the `not` does.
  - `toJson` writes its entries after the properties, but none under a key a property declares: the field says what that is.
  - A property whose field would have that name is numbered (`additional_properties` is `additionalProperties2`).
  - Without them, the keys no property declares are dropped when decoding: they are not kept, so they are not written back either.
- A `patternProperties` pattern of fixed text anchored at both ends, as [Values](#values) reads it (`^(a|b)$`), names its keys. Each is a property, as if `properties` declared it, of the types of every pattern that matches it: `{ patternProperties: { "^(a|b)$": { type: number } }, additionalProperties: false }` is a class of `num? a` and `num? b`, closed to them.
- `additionalProperties: false` (with no `patternProperties` but those that name their keys) closes the object.
  - Decoding a class does not check for keys it neither declares nor rules out (below), but a union does: no closed member takes an object with a key it does not allow, but the one its `discriminator` names (see [Decoding unions](#decoding-unions)).
  - A key required outside `properties` of a closed object leaves no object: `Never`.
- A property that `not`, the exclusion between `oneOf` members, `dependentRequired`, `dependentSchemas` or `propertyNames` rules out is **absent**. So is one not required whose schema admits no value (`false`, or a `oneOf` of one `$ref` twice). The class has no field for it, and decoding rejects an object that has it (`$.secret: expected no value, got a string`), closed or open. Decoding does the same for the keys `minProperties` / `maxProperties` leave out of a class (below).

### `minProperties` and `maxProperties`

- Of a closed object, they are counted over the sets of its declared keys that can be present together, required ones among them:
  - None is `Never`.
  - One makes its keys required and the others absent.
  - Several are an `anyOf`, of a class for each set of as many of its other keys as `maxProperties` leaves room for beside the required ones (all of them, where it leaves room for all), and each set of as many of those as `minProperties` asks for beside the required ones, in the order of the keys. Each class requires the keys of the second set, has the rest of the first optional, and the other keys absent.

  `{ a, b, c }` with `minProperties: 2` is a class requiring `a` and `b`, one `a` and `c`, and one `b` and `c`. With `maxProperties: 1` instead, it is a class with `a` alone, one with `b` alone and one with `c` alone, each optional.
- Of an open object, whose other keys count too:
  - Required keys past `maxProperties` are `Never`.
  - As many as `maxProperties` close it.
  - Fewer are an `anyOf` of a class for each set of as many of its other properties as it leaves room for, the rest absent (`{ a, b }` with `maxProperties: 1` is a class without `b` and one without `a`).
  - `minProperties` says nothing.
- The keys a view leaves out (`readOnly` in a request) are not counted.
- `maxProperties` is read before `minProperties`. One that makes the classes more than 1000 is not read, with a note (`maxProperties is ignored: which keys are there makes more than 1000 cases`, or `minProperties`).

### `dependentRequired` and `dependentSchemas`

- `dependentRequired: { a: [c] }` is "without `a`, or with `c`", and `dependentSchemas: { a: S }` "without `a`, or as `S` says". Each is an `anyOf` of a class without `a` (absent) and a class with `c` required (met with `S`).
  - The keys of `dependentRequired`, then those of `dependentSchemas`, are met in their order as `allOf` members are: each class of one with each of the next.
  - A class is left out where it requires a key it leaves out, or where another class admits every object of it by what the keys ask (`{ a: [c], b: [c] }` is a class without `a` and `b`, and one with `c`).
- The values of other kinds pass the keys. Where the schema has them too, it is a union of that `anyOf`, as one variant, and those values: `{ type: [object, string], dependentRequired: { a: [c] } }` is the classes or a `String`; without `type`, `{ dependentRequired: { a: [c] } }` is them, `List<Object?>`, `String`, `num`, `bool` or `null`. In an `allOf` member, those values are of the kinds the schema around it is.
- These keys ask nothing: a key no object has; one whose keys every object has (required); a `dependentSchemas` key whose `S` admits every object or says only what no Dart type says (bounds, lengths, patterns). Where an object may have the key, a key `S` declares is a field of any value all the same, as one that an `if` / `then` / `else` not read declares ([below](#if--then--else)); so where the key makes more than 1000 cases.
- Where `a` is required, every object is "with `c`" (as `S` says), so there is no class without `a`. The values of other kinds pass all the same: `{ type: [object, 'null'], required: [a], dependentSchemas: { a: { type: object, required: [c] } } }` is a class of `a` and `c`, or `null`. Where `S` is a union and another key is optional, the union with those values has a variant for each case of the keys (itself a union of what `S` leaves), not the `anyOf` as one.
- Where `c` can be in no object (a closed object does not allow it, or something else rules it out) or `S` admits no object, `a` is absent, and so on for the keys that depend on `a`. Where `a` is required too, there is no object.
- A key left out of the view (`readOnly` in a request) is not asked for.
- Each key that asks something of objects with it and without it doubles the cases of those before it. One that makes them more than 1000 is not read, nor is any after it, with a note at each (`dependentRequired is ignored for this key: which keys are there makes more than 1000 cases`, or `dependentSchemas`).

### `propertyNames`

- `propertyNames` that lists the keys closes the object to them: by `enum`, `const`, or `anyOf` / `oneOf` members that list them (a key two `oneOf` members list is in none). They are its fields, of the types its properties, `patternProperties` or `additionalProperties` give them: `{ propertyNames: { enum: [a, b] }, additionalProperties: { type: string } }` has `String? a` and `String? b`.
- So does `propertyNames` whose own `pattern` is fixed text anchored at both ends, as [Values](#values) reads it. It closes the object to the texts the pattern matches that its other keywords do not reject (`{ pattern: "^(a|bb)$", maxLength: 1 }` to `a`).
- `propertyNames` that rules out keys by value (`not: { enum: [...] }`) makes those properties absent (`Never` where one is required).
- Other `propertyNames` are ignored, as a Dart class or map is keyed by any string. They get a warning where they rule out keys the object admits otherwise, beside a `$ref` and inside its properties, items and other values too. They get none where the schema is any value (`Object?`).

## Arrays

- `items: T` is `List<T>`; without `items`, `List<Object?>`.
- `minItems` and `maxItems` are not typed. But lengths that admit no array (`maxItems` below `minItems`) are `Never`, and `maxItems: 0` is `List<Never>`.
- `prefixItems` that admit one length only (`items: false` with as many `minItems`) are a class of their types, not a record, whose `==` compares a list or map in it by identity.
  - It is named as a class is. Its fields are the items by position (`item1`, `item2`, …) and the constructor's positional arguments (`Pair('a', 1)`). Its JSON is the array, `[String, int]`.
  - It has `fromJson`, which decodes the array, `toJson`, which writes it, `==` and `hashCode` by content, and `toString` (`Pair(a, 1)`).
  - Under freezed, it is a freezed class of the items ([serializers](serializers.md)).
- `items` alone with a fixed length is `List<T>`.
- `prefixItems` that admit several lengths are `List<T>` where one position's type holds every other's (the first such), without a note.
  - `[num, ...int]` is `List<num>`, and a position of any value makes `List<Object?>`.
  - A typedef holds what the type it names does: `[String, ...Str]` with `typedef Str = String` is `List<String>`, `[Str, ...String]` `List<Str>`.
  - Otherwise they are `List<Object?>`, with a note (`a list whose items differ by position is List<Object?> where its length varies`).
  - The positions are met across the branches of the schema first.
- A position that admits no value ends the list before it: `false`, or keywords that admit none, also where the parts met there meet nowhere. `prefixItems: [{ type: string }, false]` is `List<String>`, and a `minItems` past it leaves no array (`Never`).
- So do `items` that admit no value past the prefix, as `items: false`: `{ items: { not: {} }, minItems: 1 }` is `Never`, and a `oneOf` member that it is is left out.
- `uniqueItems` is not checked: a `List` may hold the same value twice. Only where the items admit fewer values than `minItems` asks for is there no array: `Never`.

### `contains`

`contains` is read where it decides the items' type:

- Where every item matches it (`contains: {}`), it is a count of items: `minContains` a `minItems` and `maxContains` a `maxItems` (`items: { type: string }, contains: {}, maxContains: 2` is `List<String>`).
- Under `unevaluatedItems: false`, where the items it matches are the ones left. Its `minContains` and `maxContains` count them where it is the schema's own, and which `prefixItems` match it is told.
- In a list of bounded length (`items: false` past `prefixItems`, or `maxItems`, but not one that a position that admits no value ends), where it asks for one item at least (no `maxContains`, and no `minContains` but 1) and one place alone can hold an item it admits: that item is then of its type, and the list is as long as that at least.
  - `prefixItems: [{ type: number }, { type: [string, number] }], items: false, contains: { type: string }` is `(num, String)`, and `maxItems: 1, contains: { type: string }` is `List<String>`.
  - The bound counts also where an `allOf` member or a `$ref` target gives it: `{ items: { type: string }, contains: { const: a }, allOf: [{ maxItems: 1 }] }` is a list of the one item `a`.
  - Where no place can hold one, there is no array (`Never`).
- With `maxContains: 0` (and `minContains: 0`), where the items are what it does not admit: by kinds, keys or property values, or `null` or a boolean it lists (`items: { type: [string, integer] }, contains: { type: string }` is `List<int>`), or, where `items` lists the values, those it rejects. A position of `prefixItems` whose every value it admits ends the list before it, where it admits none of the positions before: `prefixItems: [{ type: number }, { const: abc }], contains: { minLength: 3, type: string }` is `List<num>`. Where no Dart type says them, it is ignored with a warning (`contains is ignored: Dart has no type for the items it does not admit`).

Otherwise a list does not say which items match, and `contains` is ignored with a warning, as is `maxContains`.

- One that every array the other keywords admit meets says nothing, without a warning.
- So does one that says no more than a length, which is not typed: every array of some lengths meets it, and none of the others does. `{ prefixItems: [{ type: string }], items: { type: integer }, contains: { type: string }, maxContains: 1 }` leaves out the empty array alone.
- `{ items: { type: integer }, contains: { type: string } }`, which no array meets, is `List<int>` with the warning, as the type does not say so.

Which of these it is, is told from the items by place (each of `prefixItems`, and those past them):

- Every item at a place matches where one of these holds:
  - it is of a kind that the `type` of the `contains` names, with nothing but annotations beside that `type`;
  - its schema is that of the `contains`, keyword for keyword, and what they refer to is the same;
  - its schema lists its values, and the `contains` admits each.
- None does where it is of no kind the `contains` admits, or its schema lists its values and the `contains` rejects each.
- What the `contains` says by other schemas (a `$ref`, `allOf`, `anyOf`, `oneOf`, `if`, or those of a value's keys or items) is read for its kinds alone: `{ items: { type: string }, minItems: 1, contains: { $ref: Str } }` is warned of.
- Under an `unevaluatedItems` it is told from the items by class too (each value they list, `null`, the booleans, each kind), within these limits:
  - at most six of the item schemas say more of an item than its kind (`minLength`);
  - the prefix is 30 items long at most, with 30 classes at most past it;
  - the arrays to read (as long as the counts and lengths the schema asks tell apart) are 20,000 at most.

  Past them it is told by place alone.

`minContains` above `maxContains` admits no array. So does `maxContains: 0` without `minContains: 0`, as `minContains` is 1 where it is not given.

## Values

- `enum` and `const` list values. The values the schema's other keywords reject are left out, as are those its `allOf`, `anyOf` and `oneOf`, its `not`, its `if` and the schemas its references reach reject, wherever the list is: `{ enum: [1, 1.5], allOf: [{ oneOf: [{ type: number }, { type: integer }] }] }` lists `1.5`, as `1` is of two members. So are those that any of several schemas that state a property, the items or the values of other keys rejects. These keywords are read:
  - its kinds and `nullable`;
  - lengths: of a string counted in characters (`"😀"` is one); of an array its count of items, as `minItems`, `maxItems`, a `contains` every item matches, `uniqueItems` and an `unevaluatedItems: false` beside a `contains` bound it;
  - the items of an array (`items`, `prefixItems`), and how many of them match its `contains` (`minContains`, `maxContains`), which is warned of only where it is not decided for a value (for a pattern Dart cannot read): `{ enum: [[1], [a]], contains: { type: string } }` lists `[a]` alone;
  - the keys of an object (`required`, `minProperties`, `maxProperties`, `additionalProperties: false`, `propertyNames`, the keys the exclusion between `oneOf` members rules out) and their values (`properties`, `patternProperties`, `additionalProperties`);
  - `unevaluatedProperties` and `unevaluatedItems`, of the keys and items that the schemas that admit the value do not evaluate, also where that depends on the value: `{ enum: [{ a: 1 }, { z: 1 }], allOf: [{ properties: { a: {} } }], unevaluatedProperties: false }` lists `{ a: 1 }` alone;
  - `pattern`, an ECMA-262 pattern; one Dart cannot read leaves out nothing;
  - bounds and `multipleOf`, compared as decimals (`0.3` is a multiple of `0.1`).
- A list left empty is `Never`. Values are compared by value: `1` and `1.0` are one value, objects whatever the order of their keys.
- Of the listed values, those of one kind are an `enum` of that kind (`json` a `String`, `int`, `num` or `bool`); those of several kinds, an `enum` whose `json` is an `Object`. Decoding compares the JSON with each value (objects and arrays by content).
- A schema of strings alone (by its own `type`, `null` aside) that lists no values lists the strings its own keywords admit where they fix them:
  - `""` where `maxLength` is 0;
  - where its `pattern` is fixed text anchored at both ends, the texts it matches that its lengths admit. Fixed text is characters, a class or escape of one character among them, groups and `|`, each alternative between `^` and `$`: `^(asc|desc)$`, `^a$|^b$`.
- A schema of numbers alone (`integer` or `number`) that lists no values lists the one value its bounds and `multipleOf` admit, where they admit one (`{ type: integer, exclusiveMinimum: 4, exclusiveMaximum: 6 }` lists `5`).
- Such values are then typed as listed values are (`{ type: string, pattern: "^(asc|desc)$" }` is an `enum` of `asc` and `desc`).
- Otherwise `pattern`, `minLength`, `maxLength`, `minimum`, `maximum`, `exclusiveMinimum`, `exclusiveMaximum`, `multipleOf` and `format` do not narrow a type. A string they constrain is `String`, a number `int` or `num`, however few values they admit: `{ type: integer, minimum: 1, maximum: 5 }` is `int`, as an `enum` of its values would be no number, and `{ type: string, pattern: "^[ab]$" }` is `String`.
  - Decoding does not check them. The doc comment notes them, all but `format` (see [Doc comments](#doc-comments)).
  - Only where they admit no value is the type `Never` (`minLength` above `maxLength`, bounds with no integer between them).
- In 3.0, `exclusiveMinimum` / `exclusiveMaximum` are booleans that make `minimum` / `maximum` exclusive. In 3.1 and 3.2 they are bounds of their own, and the tighter one applies.

### Numbers

- `type: integer` is `int`. Decoding accepts a JSON number that is an integer, as JSON Schema defines integers by their value. So `1.0` and `1E2`, which `jsonDecode` gives as `double`, decode as `1` and `100`, and a union's integer variant takes them.
- So does 3.0. A 3.0 document is read as OpenAPI 3.0.4 says, whatever its patch version (OpenAPI says tools should not consider it). 3.0.4 defines integers mathematically, `1.0` among them, where 3.0.3 and before said a JSON number without a fraction or exponent part.
- `type: number` is `num`, which holds the `int` or `double` `jsonDecode` gives. `format: float` and `double` are `double`, which decoding makes of an integer too.
- An integer outside the 64-bit range of a Dart `int` on the VM is a `double` once `jsonDecode` has read it, so an `int` field rejects it (`expected an integer, got a number`).
- A listed value no Dart number holds as it is is left out, with a warning: an integer outside that range where no listed value has a fraction (among fractions it is a `double`, as below), or a number past a `double`'s (`1e400`, `1e-400`).
  - The warning is `9223372036854775808 is left out: no Dart int holds it` (`number` where the values have a fraction).
  - So is an array or object with such a number in it (`[1e400] is left out: no Dart value holds it`).
  - As no Dart type admits such a value, a `not` that lists one asks nothing of it, and one that `not: { not: X }` lists is left out without a warning.
- Where no listed value has a fraction, a number written with a zero fraction is an `int` (`5e2` is `500`). Otherwise each value is the Dart number its notation gives (`1e10` among fractions is `10000000000.0`).
- On the web, Dart numbers are JavaScript numbers: integers past 2^53 lose precision when decoded, and an `enum` or `const` integer past 2^53 does not compile (`The integer literal … can't be represented exactly in JavaScript`).

## `$ref`

### Resolution

- `$ref` is resolved as JSON Schema 2020-12 does: JSON Pointers, `$anchor`s and `$dynamicAnchor`s, and the `$id`s the document declares, relative to the nearest `$id` (3.1 and 3.2).
- Those inside `default`, `example`, `examples`, `const` and `enum` are data and name nothing. A property, component, response or other entry named so is not data (`responses: { default: … }`), nor is what a `$ref` leads into by a JSON Pointer (`#/x-shapes/default`), wherever that `$ref` is in the document or in the files it reaches.
- A YAML alias is a schema of its own wherever it is: the `$ref`s in it resolve against the `$id` around that place.
- The `$id`s, and the anchors, that another file declares are known in that file alone; two files may declare the same. The document's `$id`s are known in every file that does not declare the same.
- `$dynamicRef` reaches the `$dynamicAnchor` of its name in the outermost schema resource the value was reached through, where it first resolves, as a `$ref` would, to a `$dynamicAnchor`. Where it first resolves to anything else (a JSON Pointer, an `$anchor`), it is that `$ref`, as JSON Schema 2020-12 says.
- A `$ref` is an error at the `$ref` where it is not a string, is not a URI reference, has a malformed percent-encoding, or its target is not found.
  - This holds wherever it is in a schema that is read, also in a part no Dart type says: a `not`, a `contains`, an `if` / `then` / `else` ignored with a warning, and the schemas such a part reaches.
  - One in what is not read is not: in `$defs` no `$ref` reaches, `contentSchema`, an `x-` key, and a `then` or `else` without `if` (an `if` without `then` and `else` is read, though it asks nothing).
- Parameters, request bodies, responses, headers, path items and (3.2) media types may be `$ref`s. In 3.1 and 3.2, a `description` next to the `$ref` to a parameter, request body, response or header replaces the target's, as OpenAPI says it does for every object with a `description`.

### Cycles

- A schema that reaches itself without an object or array in between is an error. What it reaches through is the `$ref`, `$dynamicRef`, `allOf`, `anyOf`, `oneOf`, `not`, `if` / `then` / `else` and `dependentSchemas` that are read, whether or not a Dart type says them (`A: { $ref: A }`, a `oneOf` with itself as a member, `A: { not: { $ref: A } }`).
- The error names the schemas on the way: the component schemas among them where there are two or more (`Tree → Tree`), else each by the last token of its location (`loop → 1 → loop`; `#` is a file's root).
- A `typedef` cannot refer to itself but through a class or union. A schema whose type reaches the schema itself through lists, maps and `typedef`s alone is instead a class that holds its value, of the name the `typedef` would have:
  - `Nested: { type: array, items: { $ref: Nested } }` is `class Nested` of `final List<Nested> value`, made with it as the one positional argument: `Nested([Nested([])])`.
  - `Tree: { type: object, additionalProperties: { $ref: Tree } }` holds a `Map<String, Tree>`.
  - It has `fromJson`, which decodes the value, `toJson`, which writes it, `==` and `hashCode` by content, and `toString`.
  - Where the schema admits `null` too, it holds the rest, and its uses are `Nested?`.
  - A schema in a named one that refers to itself through a class is written out, as any other list or map there is: `children` of `Page: { type: object, properties: { children: { type: array, items: { type: object, properties: { children: { $ref: '#/components/schemas/Page/properties/children' } } } } } }` is `List<PageChildrenItem>`, in `Page` and in the item. So is one outside the named schemas that a JSON Pointer reaches.
  - In a union it is a member as a `typedef` is, which a variant holds.
- So is each of several that reach themselves through each other, whichever the document has first: `A: { type: array, items: { $ref: B } }` and `B: { type: array, items: { $ref: A } }` are `class A` of `final List<B> value` and `class B` of `final List<A> value`. One among them in a named schema is written out beside those with a name of their own: `parts` of `Book: { type: object, properties: { parts: { type: array, items: { $ref: Part } } } }`, with `Part: { type: array, items: { $ref: '#/components/schemas/Book/properties/parts' } }`, is `List<Part>`, and `class Part` holds a `List<List<Part>>`. One that only holds such a list or map is a `typedef`.
- A named union that a union inside it has as a member is a variant of that one, as anywhere else: `RichText: { oneOf: [{ type: string }, { type: array, items: { anyOf: [{ $ref: Link }, { $ref: RichText }] } }] }` makes `LinkOrRichText` of `Link` and `RichText`, which implements it.
- A union that has the `typedef` it is in as a member is named by where it is, not by its members, and serves no other: `Lines: { type: array, items: { anyOf: [{ type: string }, { $ref: Lines }] } }` is `typedef Lines = List<LinesItem>;`, with `LinesItemString` and `LinesItemLines`. So is each union that holds itself through lists, maps, `typedef`s and other unions without a name alone, with no class or named union between.
- A schema without `type` that says of its items or values only that they are of the schema itself says nothing of any value: `Folders: { additionalProperties: { $ref: Folders } }` is `Object?`.
- The schemas that a property, an item or the value of another key meets make one type where a value inside it meets them again, in whatever order. Of `Question: { type: object, properties: { text: { type: string }, next: { $ref: Answer } } }` and `Answer: { type: object, properties: { score: { type: integer }, next: { $ref: Question } } }`, `Exchange: { allOf: [{ $ref: Question }, { $ref: Answer }] }` has an `ExchangeNext? next`, whose own `next` is an `ExchangeNext?` too.

### Keywords next to `$ref`

- In 3.0 the keywords next to `$ref` are ignored, `description` among them, and a `type` that is not a string, as OpenAPI 3.0 ignores a Reference Object's other fields. In 3.1 and 3.2 they meet the target.
- A reference whose other keywords add nothing to the target's type, nor a note, is the target's declaration (`typedef Short = Items;`), also where they document or bound only what is inside a property, bound only values of one kind (`{ $ref: Event, if: { type: string }, then: { minLength: 2 } }`), or say the kinds of a union or the properties of an object in another order. The schemas it is met with meet what no Dart type says there too: with `Short: { $ref: Code, maxLength: 3 }`, `{ allOf: [{ $ref: Short }], enum: [ab, abcd] }` lists `ab` alone. Otherwise the schema is a declaration of its own: so where they leave `null` out of a property's value, leave a list of `prefixItems` one length (`{ $ref: Pair, minItems: 2 }`), leave a list only its empty one (`maxItems: 0`) or none, leave the item that matches a `contains` one place, keep other keys (`additionalProperties: true`), or make a number a `double`.
- Where they declare a property whose schema reaches the schema itself, which is not read yet then, the two are compared by Dart type, fields in any order. `Folder: { allOf: [{ $ref: Item }], properties: { parent: { $ref: Folder } } }` is `typedef Folder = Item;` beside `Item: { properties: { name: { type: string }, parent: { $ref: Item } } }`. They stay two where the schema is a union with `null` that a union inside the target has as a member beside the target, as it is still being made there.

### Other files

- Other files (`schemas/User.yaml`, `common.json#/Error`) resolve against the base URI where the `$ref` is: the file it is in, an `$id`, or the `$self` (3.2) of the document or of the file it is in.
- Each file is read once, JSON or YAML by its content. It is known by where it is read, not found by its `$self`.
- But a 3.2 file's `$self`, resolved against where it is read, is its base URI inside it, as the document's is: `$self: shared/common.yaml` in `common.yaml` makes its `detail.yaml` `shared/detail.yaml`, and its `#/…` and `common.yaml#/…` itself.
- A `$self` that is not a URI reference is an error at that file's `#/$self`.
- URLs are not fetched (`cannot read https://…: only local files are read`), so one a file's `$self` makes absolute is not either.

### Names of reached schemas

- A schema reached outside the named schemas by a JSON Pointer is named after the pointer's last token (`#/components/x-parts/Part` is `Part`) where it is a declaration (a class, union or `enum`). What is inside such a declaration, or inside a list or map that refers to itself, is named after it, as inside a named schema: the items of a list `#/components/x-parts/Menu` whose items have `children` of that list are `MenuItem`, the member titled `Card` of a union `#/components/x-parts/Payment` is `PaymentCard`, and `PaymentCardInput` what is sent of it. So is a member of a union or a position of `prefixItems` that a pointer reaches itself, before the schema it is in: `#/components/x-parts/Payment/oneOf/1` is `PaymentObject2`. Not a member that is another schema in its union, as that says more than a `type` beside its members, the member admits `null`, or a `oneOf` takes a key or value out of it that another member asks or admits (of `oneOf: [{ type: object, required: [a] }, { type: object, required: [b] }]`, the second has no `a`), nor one inside another member that has no `title`: these are named after the pointer's last token (`$1`). Inside any other list or map, types are named after where it is reached first. Its write view is named as an inline declaration's is ([Names](#names)): `PartInput` where `Part` is declared too, or else `Part`. One reached by an `$anchor` is named after where it is reached first, also where the union it is a member of is left with it.
- A schema in another file is named after the first component that is only a `$ref` to it (a `title` beside the `$ref` too), or else after its file or the last token of the pointer into it (a member of a union as above: `parts.yaml#/Fee/oneOf/1` is `FeeObject2`). But one with a `$dynamicRef` that reaches another schema from there than from the file alone is a declaration of its own there, named after where it is. The name is its own also where only its write view is declared: beside such an `ItemInput`, another schema `Item` is `Item2`.
- So is a schema inside a named schema (a property's, an item's) where it is a declaration: `ShipTo: { $ref: '#/components/schemas/Order/properties/shipTo' }` makes `Order`'s `shipTo` a `ShipTo`. Where it is not, the component is a `typedef` of its type.
- One in the `$defs` of a named schema is named after where that schema refers to it, whatever reaches it first: `Shop: { properties: { home: { $ref: '#/components/schemas/Shop/$defs/Place' } }, $defs: { Place: … } }` makes `ShopHome`. Where that schema does not, it is named after where it is reached first.
- One that no component names keeps the name it has where it is, if it is made there before a `$ref` reaches it: a property of a schema in another file made before (`ItemSize`), the body of an operation (`AddNoteRequest`).

## `not`, `if` / `then` / `else`, `unevaluated*`

### `not`

- `not: X` keeps what X rejects where a Dart type can say it:
  - other kinds (`{ type: [string, "null"], not: { type: "null" } }` is `String`);
  - an object without some keys (absent keys);
  - arrays of other lengths (`not: { minItems: 1 }` is `List<Never>`);
  - listed values;
  - property values (`not: { properties: { kind: { const: a } }, required: [kind] }`: `kind` is not `a`).
- Of a schema that lists values, any `not` is decided on each, by all its keywords, and the values it admits are left out (`{ enum: [[1, 1], [1, 2]], not: { uniqueItems: true } }` is `[1, 1]`).
- Otherwise it is ignored, with a warning: `not is ignored: Dart has no type for what it leaves out`. So it is also where a value is not decided, as by a `pattern` Dart cannot read. A kind it rejects every value of is left out all the same: `{ type: [object, 'null'], not: { minProperties: 3 } }` has no `null`, which passes `minProperties`. Where it leaves out the integers of the numbers, which no Dart type says, they stay, with that warning, and the other kinds it rejects are left out: `{ type: [object, string, number], not: { type: [string, integer] } }` has no `String`.
- A value `not` lists is left out of what lists values. Out of a kind that does not list it (`type: string`, `not: { const: "" }`), it cannot be, but where it is the one value of its kind: `true` where `false` is left out, `{}` of an object that can have no key (closed to none, or to keys whose schemas admit no value, `maxProperties: 0`, `propertyNames: false`), `[]` of `maxItems: 0` or of an array whose first item can have no value. That value gets a warning where another value `not` lists is left out (`not is ignored for this value: Dart has no type that leaves it out`); else the `not` gets the warning above.
- So it is where the `not` is in a schema read with the value: an `allOf` member, a `$ref` or `$dynamicRef` target, or a part of an `if` / `then` / `else` (for the values of that part).
  - This holds also of a kind that schema says nothing of but passes: with `X: { not: { const: a }, required: [x] }`, whose `required` asks only of objects, `{ $ref: X, type: string, enum: [a, b] }` is `b` alone.
  - So it is in a `oneOf` or `anyOf` member, for the values of the kinds that member passes. The empty string goes where the schema around has `maxLength: 0` (`{ type: [object, string], maxLength: 0, anyOf: [{ required: [a], not: { const: "" } }] }` is a class), and `null` where the member's other keywords reject it (a `oneOf` of two members that pass it).
- A `not` its own schema cannot say alone is read with what the schema around admits. `{ type: string, enum: [a, b, c], allOf: [{ not: { enum: [a, c] } }] }` is `b`, and `{ type: object, properties: { kind: { enum: [a, b] } }, $ref: NotA }` with `NotA: { not: { properties: { kind: { const: a } } } }` is a required `kind` of `b`. A target's own type ignores it still, with the warning.
  - So is one in a property, the items or the values of other keys that several schemas state, wherever each does (beside a `$ref`, in an `allOf` member, in an `if`): with `Base: { properties: { color: { enum: [red, green] } } }`, `{ $ref: Base, properties: { color: { not: { const: red } } } }` has a `color` of `green`. Where one class made of it ignores it, the warning stays; so does that of one in an `if` where the values the property has do not decide it.
- `not: { not: X }` is X, but for its title, description, `readOnly` and other annotations, which are not of the schema: `not: { not: { type: string, minLength: 3 } }` is `String`. The keys and items X evaluates are not evaluated for an `unevaluatedProperties` or `unevaluatedItems` either. Where X is a union, or asks something of objects or arrays that is not in the list above (`not: { not: { minProperties: 1 } }`), it is ignored, with the warning.
- What a `not` asks of the value of a property whose schema reaches the schema being read (`next` of `Node: { properties: { next: { $ref: Node } } }`), which is not read yet then, is as what a Dart type cannot say.

### `if` / `then` / `else`

`if` / `then` / `else` is read where each side met with the rest is one Dart type:

- Where one side admits no value: the value is the other side's.
- Where `then` and `else` say only what no Dart type says (bounds, lengths of strings, patterns, annotations but `readOnly`, `writeOnly` and those that make a string [bytes](#binary-schemas) or a number a `double`, of the value or of its properties; not counts of items, which can make a list `List<Never>` or a tuple's class), and so leave its kinds and the values it lists as they are: the rest is the type. Not where the rest met with `if` is a union, as with an `if` of `oneOf` or `anyOf`, whose members are not compared one by one.
- Where `if` asks only the value of one property (`properties: { v: { type: string } }`) and the sides are objects alike but for that property (in what is `readOnly` and `writeOnly` too): one class, whose property has the values of either side, in their order, and is required where both sides require it.
- Where the sides are lists that meet as one list.
- Where the sides are objects otherwise (with `null` or not), or split by kind: a union of each side's type, `if` and `then`'s first. `{ type: object, properties: { a, b }, if: { required: [a] }, then: { required: [b] } }` is `XObject1`, with `a` and `b` required, and `XObject2`, without `a`. A kind that `then` and `else` by themselves both admit stays, as `if` tells which of them a value is of: `{ type: [string, object], if: { type: string }, then: { format: date }, else: { required: [start] } }` is a `String` or a class with `start`. It is a `oneOf` where a Dart type says the values `if` does not admit, and an `anyOf` where `else` is read for every value (below), or where what is ignored of the `if` leaves some of those values to `then` too.
- Where the schema lists values and `if` decides each (by its keywords and those of the schemas it reaches; a `pattern` Dart cannot read decides none): those it admits are met with `then` and the others with `else`. That is a `oneOf` of the two, or the values left, in their order, where both are values alone (`{ enum: [[1], [1, 2]], if: { maxItems: 1 }, then: false }` is `[1, 2]`). So it is where another of the schemas that state a property lists its values, as with [`not`](#not).

What `if`, `then` or `else` says that no Dart type says is ignored alone, with its own warning, and the rest of it is read: with `then: { required: [name], properties: { name: { type: string, not: { const: "" } } } }`, `name` is a required `String`, and the warning is at the `not`. An `if` in `then` or `else` is read with the values of that side.

Otherwise it is ignored, with a warning (`if / then / else is ignored: Dart has no type for a value that depends on another`), and nothing in it is read but the keys it declares.

A key that `if`, `then` or `else` declares (a property, or a key it requires) is a field of the class even where they are not read into the type: where they are ignored, and where they say only what no Dart type says. Its value may be any where they do not apply, so it is an `IgataOmittable<Object?>`: `{ type: object, properties: { country: { type: string } }, if: { properties: { country: { const: US } } }, then: { properties: { zip: { pattern: "^[0-9]{5}$" } } } }` is a class of `String? country` and `IgataOmittable<Object?> zip`.

- So it is wherever they are (the schema's own, those of an `allOf` member or a `$ref` target) and however they declare it (in place, by a `$ref`, an `allOf`, or a member of a `oneOf` or `anyOf`). Beside a `$ref`, a key that the target's class would drop makes a class of its own.
- Those of `allOf` members and `$ref` targets come first, then the schema's own.
- Where another part declares the property, or the key is required, the field is as that says.
- The class of `else` has the keys `if` declares, too, also where no object meets `if`.
- `minProperties` and `maxProperties` make no case of such a key: each class has it, but one that `maxProperties` closes to its required keys.
- It is documented by the title, description and `default` of the first that states each, and by no value constraint, which not every value meets.
- There is none where the object holds the key already (a map, a class with `additionalProperties`), nor for a key no object has, one a closed object or `propertyNames` does not admit. One whose schema is `false` in `if`, `then` or `else` is a field: the objects that part does not apply to may have it.
- So are the keys inside the value of a property, the items of an array and the values of a map, at any depth: with `then: { properties: { address: { properties: { zip: … } } } }`, the class of `address` has a `zip`, and with `then: { properties: { lines: { items: { properties: { note: … } } } } }`, that of each of `lines` has a `note`. Where that is a `$ref` to a class that would drop the key, it is a class of its own, named after the property, the item or the value.
- The values of a map, or of the other keys of a class, are of one class: it has the keys said of any of them.
- The keys of an `if` without `then` and `else` are not read so.

- Where the values `if` does not admit have no Dart type, `else` is read for every value, with a warning (also where only a key inside a property of it admits no value, and the class of `else` is left out for that). Such values are the numbers but the integers, or values it lists beside other values of the kinds the schema and `else` have: `if: { not: { const: a }, required: [x] }` does not admit `"a"` and the objects without `x`. A schema that lists its values has no warning where `if` decides each, as it keeps those the whole admits. Without `else`, that is the schema, so the `if` / `then` is ignored, with the warning above (`if: { properties: { kind: { const: a } } }` of a `kind` of any string).
- One that a part ignores alone, or reads only in part (the schema's own, an `allOf` member's or a `$ref` or `$dynamicRef` target's), is read with what the schema admits as a whole, where that decides it: `{ properties: { flag: { type: boolean } }, allOf: [{ if: { properties: { flag: { const: true } } }, then: false }] }` is a required `flag` of `false`. The target's own type ignores it still, with the warning.
- Several, the schema's and its `allOf` members', are read in turn, each on what those before it make: each class of a later one is a union of the classes of the ones before. In a union with one variant at most for each kind (that of a schema without `type`, or a `oneOf` of a class and a string), each is read in the variant whose kind it asks of; a member of several kinds is a variant for each then.
- `if` without `then` and `else` asks nothing, nor does a `then` or `else` without `if`, wherever they are, beside other keywords too. `not: { const: a, if: { minLength: 1 } }` leaves out `a`, `not: { if: false }` admits no value, and a `oneOf` member `{ required: [a], if: false }` only adds a required key. But an `if` beside an `unevaluatedProperties` or `unevaluatedItems` evaluates what it matches for it (see below).

### `unevaluatedProperties` and `unevaluatedItems`

- Without an applicator next to them, they are `additionalProperties` / `items`.
- With one, they apply to what the schema's parts leave: `false` closes each class to the keys evaluated, and a schema is `Map<String, V> additionalProperties` for the rest.
- One `if` / `then` / `else`, the schema's, its `$ref` target's or an `allOf` member's, read part by part as above (a class each, one list, or the one part that holds), evaluates in each part: each class is closed to the keys its parts evaluate.
- Where what is left depends on which `anyOf` member matches, on another `if` / `then` / `else` (one of several, one that is ignored, an `if` alone), or on `dependentSchemas`, they are ignored, with a warning (`unevaluatedProperties is ignored: which keys are left to it depends on …`), but in a schema that [lists its values](#values), each of which decides it. So they are where it depends so in one `oneOf` or `anyOf` member alone, whichever is first. One that is ignored evaluates every key or item all the same, so none is left to another around it (in a schema that refers to it, say): the type is as it is without that one. One that admits every value (`true`, `{}`) has the other keys read into `additionalProperties` all the same.

## Warnings and notes

A **warning** says a part of the document has a meaning the output does not. A **note** (`info`) says a part is typed wider than it says, needing no change. Each is at the keyword, once (though both views read it), in document order: those in `components.schemas` first, then the others, then those in other files, by their paths.

| Message | Where |
| --- | --- |
| `not is ignored: Dart has no type for what it leaves out` | warning, at `not` |
| `not is ignored for this value: Dart has no type that leaves it out` | warning, at the value in `not` |
| `if / then / else is ignored: Dart has no type for a value that depends on another` | warning, at `if` |
| `if / then / else: Dart has no type for the values if does not admit; else is read for every value` | warning, at `if` |
| `contains is ignored: a Dart list does not say which items match` | warning, at `contains` |
| `contains is ignored: Dart has no type for the items it does not admit` | warning, at `contains` |
| `maxContains is ignored: a Dart list does not say how many items match` | warning, at `maxContains` |
| `dependentRequired is ignored for this key: which keys are there makes more than 1000 cases` (or `dependentSchemas`) | note, at the key |
| `maxProperties is ignored: which keys are there makes more than 1000 cases` (or `minProperties`) | note, at the keyword |
| `propertyNames is ignored: a Dart map is keyed by any string` | warning |
| `unevaluatedProperties is ignored: which keys are left to it depends on …` | warning |
| `unevaluatedItems is ignored: which items are left to it depends on …` | warning |
| `unevaluatedItems is ignored: which items are left to it makes more than 1000 cases` | note |
| `decoded as <Variant> only where <member> does not decode: the keys and values Dart checks do not tell them apart` | warning, at the later `oneOf` member (of an `if` / `then` / `else`, its `else`, or `if` without one) |
| `<value> is left out: no Dart int holds it` (or `number`, `value`) | warning, at the value |
| `a list whose items differ by position is List<Object?> where its length varies` | note, at the array; at the schema of a `oneOf` / `anyOf` whose members are one such list |
| `a map whose values differ by key is Map<String, Object?>` | note |
| `named <name>, as <operation> is named <base>` | warning, at an operation |
| `named <name>, as <schema> is named <base>` | warning, at a schema of `components.schemas` another one there takes the name of |
| `OpenAPI 3.0 requires responses; none is typed` | warning, at an operation |
| `OpenAPI requires at least one response code in responses; none is typed` | warning |
| `a required request body on GET or HEAD is left out: a browser cannot send one` | warning, at `requestBody` |
| `<< merges mappings only in YAML 1.1; read as a key named <<` | warning, in YAML |
