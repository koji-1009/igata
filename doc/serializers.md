# Serializers

`-s` / `serializer:` chooses how the models' classes are written: `plain` (the default), `freezed` or `dart_mappable`.

- The JSON codec is igata's under every serializer: `fromJson(Object? json, [String path = r'$'])` and `toJson()` decode and encode as [types](types.md) says, with the same failures. `Omittable`, enums, unions (sealed classes), typedefs, the decoding helpers and the operations are the same too.
- What the serializer changes is the classes, of objects, the wrapper variants of unions and the classes that hold a value where a `typedef` would refer to itself: their `==`, `hashCode`, `copyWith` and `toString` are the library's under `freezed` and `dart_mappable`. Equality is by field, lists and maps by content, under each.
- The library's import and `part` are written only where the models have such a class; without one, `build_runner` makes no part file.
- igata's tests build every spec case and the round trips with freezed 4.0.3 and freezed_annotation 3.1.0, and dart_mappable 4.11.0 and dart_mappable_builder 4.11.0, in a package of language version 3.13, and analyze the result with no diagnostics.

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

## dart_mappable

```yaml
dependencies:
  dart_mappable: ^4.11.0
dev_dependencies:
  build_runner: ^2.10.0
  dart_mappable_builder: ^4.11.0
```

```dart
@MappableClass(generateMethods: GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify)
final class Pet with PetMappable {
  const Pet({required this.id, required this.name, this.tag = const Omitted()});

  factory Pet.fromJson(Object? json, [String path = r'$']) => _decode(json, path);

  final int id;
  final String name;
  final Omittable<String?> tag;

  Map<String, Object?> toJson() => {…};
}
```

- `dart run build_runner build` writes `models.igata.mapper.dart` beside the models, after each `igata generate`.
- dart_mappable_builder 4.11.0 asks build_runner for the syntax of each class, constructor and parameter, and build_runner 2.17.1 (with analyzer 14.7.0) resolves and parses the whole library again for each, so the build's time and memory grow with the number of classes times the size of the models: in igata's checks, the build of the models of Discord's document (533 classes) ran out of memory.
- `generateMethods` leaves out dart_mappable's own JSON code. The constructor, fields, `fromJson`, `toJson` and fixed values are plain's; `copyWith`, `==`, `hashCode` and `toString` are dart_mappable's (`pet.copyWith(name: 'Tama')`).
- A class, wrapper variant or class that holds a value is written as under plain where dart_mappable 4.11.0's code for it does not compile, or warns under the analysis igata's tests use (see [output files](cli.md#output-files)): where it has a required `Never` field (a class no value has), a field of type `Null`, a field or value whose type is a list or map of `Never` or `Null` (`List<Never>`, `Map<String, Null>`, nullable too, but not inside `Omittable`), or one whose type has a record in it (`(String, int)`, `List<(String, int)>`, inside `Omittable` too). A `typedef` of such a type counts as the type.

## Names

The names the library's generated code declares beside a type, and the names it and the models read from their imports, are not taken by the models (see [types](types.md#names)). A type name `N` is used only where the names that go with it are free too; otherwise it is numbered, as a taken name is (`ThingCopyWith2`, `Field2`).

| | `freezed` | `dart_mappable` |
| --- | --- | --- |
| beside a type `N` | `NPatterns`, `NCopyWith`, `NCopyWithImpl` | `NMapper`, `NMappable`, `NCopyWith`, `NValueCopy` |
| reserved types | `Freezed`, `Default`, `JsonKey`, `DeepCollectionEquality`, `EqualUnmodifiableListView`, `EqualUnmodifiableMapView`, `TResult` | `MappableClass`, `GenerateMethods`, `ClassMapperBase`, `MapperContainer`, `Field`, `MappableFields`, `DecodingData`, `ObjectCopyWith`, `ClassCopyWith`, `ClassCopyWithBase`, `ListCopyWith`, `MapCopyWith`, `CopyWithData`, `FieldCopyWithData`, `Then` (so `Class` is `Class2`, as `ClassCopyWith` is taken) |
| fields with `$` | `freezed`, `pragma`, `call`, `useResult` (`freezed$`) | `call` (`call$`) |

- Under `freezed`, a field named as a name its library imports (`required`, `deprecated`, `experimental`, `print`, …) keeps its name, and `toJson` reads it as `this.required`.
- Operation arguments, server variables and enum values are named as under `plain`: the library writes nothing for them.
