/// The words declarations and members are named by: enum values, the
/// variants of a union, the types in a union's name, schemas in other
/// files, and the declarations a union's member made renamed after it.
library;

import '../../loader/document.dart';
import '../../loader/pointer.dart';
import '../name_allocator.dart';
import '../nominal_ir.dart';
import '../semantics_ir.dart';

/// The name of the enum value [value], the [index]th, in [members]: its
/// [title], where that has words, else what the value says.
String enumValueName(
  Object? value,
  String? title,
  int index,
  NameAllocator members,
) {
  String raw;
  if (title != null && words(title).isNotEmpty) {
    raw = title;
  } else {
    raw = switch (value) {
      String() => value,
      int() => value < 0 ? 'minus${-value}' : '$value',
      double() => (value < 0 ? 'minus${-value}' : '$value').replaceAll(
        '.',
        '_',
      ),
      bool() => '$value',
      _ => 'value${index + 1}',
    };
  }
  if (value is double && title == null) {
    final name = '\$$raw'.replaceFirst(r'$minus', 'minus');
    return members.allocate(name);
  }
  return memberName(raw, members, reserved: reservedEnumValues);
}

/// The values of an enum of [values], each listed once and named by its
/// title of [titles] where given ([enumValueName]), and the Dart type of
/// the values.
(List<EnumValue>, String) enumValues(
  List<Object?> values,
  List<String?>? titles,
) {
  final members = NameAllocator();
  final distinct = <Object?>[];
  final names = <String?>[];
  for (var i = 0; i < values.length; i++) {
    final v = values[i];
    if (distinct.any((w) => jsonEquals(v, w))) continue;
    distinct.add(v);
    names.add(titles?[i]);
  }
  final enumValues = [
    for (var i = 0; i < distinct.length; i++)
      EnumValue(enumValueName(distinct[i], names[i], i, members), distinct[i]),
  ];
  final String valueType;
  if (distinct.every((v) => v is String)) {
    valueType = 'String';
  } else if (distinct.every((v) => v is int)) {
    valueType = 'int';
  } else if (distinct.every((v) => v is num)) {
    valueType = 'num';
  } else if (distinct.every((v) => v is bool)) {
    valueType = 'bool';
  } else {
    valueType = 'Object';
  }
  return (enumValues, valueType);
}

/// The declarations of [made] named after [from], the name a member of a
/// union (or its class) was lowered by, named after [to] instead, the
/// union's, in [types]: of the member the union is left with, the types
/// made inside it are the schema's. One named after its read view, which has
/// its name by then, keeps its own.
void renameAfter(
  NameAllocator types,
  Iterable<Decl> made,
  String from,
  String to,
) {
  for (final d in made) {
    if (!d.name.startsWith(from)) continue;
    d.name = types.allocate('$to${d.name.substring(from.length)}');
  }
}

/// The name of a union named after its members, of the types [members], each
/// of which [typeWord] names.
String sharedName(Iterable<DartType> members) =>
    [for (final t in members) typeWord(t)!].join('Or');

/// The name of the class that holds a value of [type], the [index]th variant
/// of a union named [union]. A list or map of the union's own type is named
/// by it alone (`JsonList`).
String wrapperName(String union, DartType type, int index) {
  final word = typeWord(type);
  if (word == null) return '${union}Variant${index + 1}';
  return type is! RefType && namedAfter(word, union) ? word : '$union$word';
}

/// The word naming [target], a schema in another file that no component
/// names: the file's name without its extension (`Order.yaml` is
/// `Order`), or the last token of the pointer into it (`common.json#/Error`
/// is `Error`).
String hoistedWord(Node target) {
  final pointer = target.pointer;
  if (pointer == '#') {
    final segments = target.file.url.pathSegments;
    return (segments.isEmpty ? '' : segments.last).replaceFirst(
      RegExp(r'\.(json|ya?ml)$', caseSensitive: false),
      '',
    );
  }
  return unescapeToken(pointer.substring(pointer.lastIndexOf('/') + 1));
}

/// A `oneOf` or `anyOf` member's location, with its position.
final memberAt = RegExp(r'/(?:oneOf|anyOf)/([0-9]+)$');

/// The word naming the variant of the member [v], the [index]th: its
/// title, or the kinds it says, of which, where it lists values, those
/// some value it lists is of (those oneOf leaves it): the kinds its
/// `type` says, where one says them, else those of its values.
String variantHint(Variant v, int index) {
  final literals = v.info.literals;
  var kinds = v.info.effectiveKinds & ~Kind.nul;
  if (literals != null) {
    if (v.info.typed != Kind.all) kinds = v.info.typed & ~Kind.nul;
    final listed = literals.fold(0, (k, x) => k | Kind.of(x));
    for (final kind in const [
      Kind.object,
      Kind.array,
      Kind.string,
      Kind.number,
      Kind.boolean,
    ]) {
      if (listed & kind == 0) kinds &= ~kind;
    }
  }
  final title = v.info.doc.title;
  if (title != null && words(title).isNotEmpty) return pascalCase(title);
  return switch (kinds) {
    Kind.object => 'Object${index + 1}',
    Kind.array => 'List${index + 1}',
    Kind.string => 'String',
    Kind.integer => 'Int',
    Kind.number => 'Num',
    Kind.boolean => 'Bool',
    _ => 'Variant${index + 1}',
  };
}

/// Whether the type word [word] starts with the name [name], another word
/// after it (`JsonList` with `Json`).
bool namedAfter(String word, String name) {
  if (word.length <= name.length || !word.startsWith(name)) return false;
  final next = word[name.length];
  return next.toUpperCase() == next && next.toLowerCase() != next ||
      '0123456789'.contains(next);
}

/// A word naming [type] in a union's name (`String`, `IntList`), or
/// `null` where it has none.
String? typeWord(DartType type) => switch (type) {
  PrimType(:final prim) => switch (prim) {
    Prim.string => 'String',
    Prim.integer => 'Int',
    Prim.number => 'Num',
    Prim.float => 'Double',
    Prim.boolean => 'Bool',
  },
  RefType(:final decl) => decl.name,
  // A list or map of any value is the list or map.
  ListType(item: AnyType()) => 'List',
  MapType(value: AnyType()) => 'Map',
  ListType(:final item) => switch (typeWord(item)) {
    final word? => '${word}List',
    null => null,
  },
  MapType(:final value) => switch (typeWord(value)) {
    final word? => '${word}Map',
    null => null,
  },
  BytesType() => 'Bytes',
  _ => null,
};
