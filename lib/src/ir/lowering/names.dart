/// The words declarations and members are named by: enum values, the
/// variants of a union, the types in a union's name.
library;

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
