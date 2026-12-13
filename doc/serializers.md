# Serializers

`-s` / `serializer:` chooses how the models' classes are written: `plain` (the default), `freezed` or `equatable`.

- The JSON codec is igata's under every serializer: `fromJson(Object? json, [String path = r'$'])` and `toJson()` decode and encode as [types](types.md) says, with the same failures. `Omittable`, enums, unions (sealed classes), typedefs, the decoding helpers and the operations are the same too.
- What the serializer changes is the classes, of objects, the wrapper variants of unions and the classes that hold a value where a `typedef` would refer to itself: their `==`, `hashCode`, `copyWith` and `toString` are freezed's under `freezed`, and their `==`, `hashCode` and `toString` equatable's under `equatable`. Equality is by field, lists and maps by content, under each.
- An array of one length whose items differ (`prefixItems`, [types](types.md#arrays)), a class of its items, is a freezed class under `freezed`: its fields are the items by position, `item1`, `item2`, …, the factory's positional arguments (`const factory Pair(String item1, int item2) = _Pair;`), and `fromJson` and `toJson` read and write the array. As a member of a union, it implements the union, with no wrapper, as a class of an object does.
- freezed's import and `part` are written only where the models have such a class; without one, `build_runner` makes no part file.
- igata's tests build every spec case and the round trips with freezed 4.0.3 and freezed_annotation 3.1.0, and run them with equatable 3.0.0, each in a package of language version 3.13, and analyze the result with no diagnostics.

## plain

```dart
final class Pet {
  const Pet({required this.id, required this.name, this.tag = const Omitted()});

  factory Pet.fromJson(Object? json, [String path = r'$']) => _decode(json, path);

  final int id;
  final String name;
  final Omittable<String?> tag;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    if (tag case Present(value: final tag$)) 'tag': tag$,
  };

  Pet copyWith({int? id, String? name, Omittable<String?>? tag}) => …;
  // ==, hashCode, toString
}
```

The models import nothing but the runtime's `BinaryContent` (where a multipart part is binary), and need no build step.

## freezed

```yaml
dependencies:
  freezed_annotation: ^3.1.0
dev_dependencies:
  build_runner: ^2.10.0
  freezed: ^4.0.1
```

```dart
@Freezed(fromJson: false, toJson: false)
abstract class Pet with _$Pet {
  const factory Pet({
    required int id,
    required String name,
    @Default(Omitted<String?>()) Omittable<String?> tag,
  }) = _Pet;

  const Pet._();

  factory Pet.fromJson(Object? json, [String path = r'$']) => _decode(json, path);

  Map<String, Object?> toJson() => {…};
}
```

- `dart run build_runner build` writes `models.igata.freezed.dart` beside the models, after each `igata generate`.
- freezed 4 needs Dart 3.13 or later (freezed 3's output does not compile at language version 3.14). `fromJson: false, toJson: false` turn off freezed's own JSON code, whatever `build.yaml` says.
- The factory's arguments are the plain constructor's, in the same order and required alike: an `Omittable` one defaults to `@Default(Omitted<T?>())`, `additionalProperties` to `@Default(<String, V>{})`, and an optional one of type `Null` (a property that admits only `null`, under `--no-omittable`) to `@Default(null)`, as freezed takes a type without `?` for one that does not admit `null`. Their doc comments and `@Deprecated` are on the arguments.
- A class that is a union's member `implements` the union (`abstract class Cat with _$Cat implements Pet`); a wrapper variant is `const factory PetString(String value) = _PetString;`, and so is a class that holds a value, without the union (`const factory Nested(List<Nested> value) = _Nested;`).

## equatable

```yaml
dependencies:
  equatable: ^3.0.0
```

```dart
final class Pet with Equatable {
  const Pet({required this.id, required this.name, this.tag = const Omitted()});

  factory Pet.fromJson(Object? json, [String path = r'$']) => _decode(json, path);

  final int id;
  final String name;
  final Omittable<String?> tag;

  Map<String, Object?> toJson() => {…};

  Pet copyWith({int? id, String? name, Omittable<String?>? tag}) => …;

  @override
  List<Object?> get props => [id, name, tag];
}
```

- The classes are plain's, with the same constructor, fields, `fromJson`, `toJson` and `copyWith`, but for `==`, `hashCode` and `toString`: each mixes in `Equatable` and lists in `props` the fields plain compares, `additionalProperties` last; a wrapper variant and a class that holds a value list `value`, and a tuple's class its items. `Equatable` compares and hashes them, lists, maps and sets by content, and writes them in `toString` where `stringify` (`EquatableConfig.stringify`, `true` in debug mode) says so: `Pet(1, Tama, Omitted())`.
- No build step: the models import `package:equatable/equatable.dart` where they have such a class.
- A class that is a union's member is `final class Cat with Equatable implements Pet`. A union whose variants are all `Equatable` (classes, wrappers, and unions whose variants all are) implements `Equatable` too, `sealed class Pet implements Equatable`, so the union is its members' one nearest common supertype, which Dart infers for a list or conditional of them (`[cat, dog]` is a `List<Pet>`). A union with an `enum` among its variants, which is no `Equatable`, does not, and there `[cat, dog]` of its two classes is a `List<Object>`: give the type (`<Pet>[cat, dog]`).

## Names

The names freezed's generated code declares beside a type, and the names it, equatable's members and the models read from their imports, are not taken by the models (see [types](types.md#names)). A type name `N` is used only where the names that go with it are free too; otherwise it is numbered, as a taken name is (`ThingCopyWith2`, `Freezed2`, `Equatable2`).

| | `freezed` | `equatable` |
| --- | --- | --- |
| beside a type `N` | `NPatterns`, `NCopyWith`, `NCopyWithImpl` | none |
| reserved types | `Freezed`, `Default`, `JsonKey`, `DeepCollectionEquality`, `EqualUnmodifiableListView`, `EqualUnmodifiableMapView`, `TResult` | `Equatable`, `EquatableConfig` |
| fields with `$` | `freezed`, `pragma`, `call`, `useResult` (`freezed$`) | `props`, `stringify` (`props$`) |

- Under `freezed`, a field named as a name freezed's library imports (`required`, `deprecated`, `experimental`, `print`, …) keeps its name, and `toJson` reads it as `this.required`.
- Operation arguments, server variables and enum values are named as under `plain`: neither serializer writes anything for them.
