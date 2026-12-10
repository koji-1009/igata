/// Stage 2: Dart declarations and types.
library;

import 'semantics_ir.dart';

/// A Dart type of a value in the models.
sealed class DartType {
  const DartType({required this.nullable});

  /// Whether `null` is a value of it (`T?`).
  final bool nullable;

  /// This type, nullable.
  DartType get asNullable;

  /// This type, not nullable.
  DartType get nonNull;
}

/// `Object?`: any JSON value; `Object`: any but `null`.
final class AnyType extends DartType {
  /// The type.
  const AnyType({super.nullable = true});

  @override
  DartType get asNullable => const AnyType();

  @override
  DartType get nonNull => const AnyType(nullable: false);

  @override
  bool operator ==(Object other) =>
      other is AnyType && other.nullable == nullable;

  @override
  int get hashCode => nullable ? 1 : 0;
}

/// `Never`: no value.
final class NeverType extends DartType {
  /// The type.
  const NeverType({super.nullable = false});

  @override
  DartType get asNullable => const NeverType(nullable: true);

  @override
  DartType get nonNull => const NeverType();

  @override
  bool operator ==(Object other) =>
      other is NeverType && other.nullable == nullable;

  @override
  int get hashCode => nullable ? 3 : 2;
}

/// The primitive Dart types JSON values decode to.
enum Prim {
  /// `String`.
  string('String'),

  /// `int`.
  integer('int'),

  /// `num`.
  number('num'),

  /// `double`.
  float('double'),

  /// `bool`.
  boolean('bool');

  const Prim(this.dart);

  /// The Dart type name.
  final String dart;
}

/// A primitive type.
final class PrimType extends DartType {
  /// The type.
  const PrimType(this.prim, {super.nullable = false});

  /// Which primitive.
  final Prim prim;

  @override
  DartType get asNullable => PrimType(prim, nullable: true);

  @override
  DartType get nonNull => PrimType(prim);

  @override
  bool operator ==(Object other) =>
      other is PrimType && other.prim == prim && other.nullable == nullable;

  @override
  int get hashCode => Object.hash(prim, nullable);
}

/// Binary content: the runtime's `BinaryContent`, which a request sends (a
/// body or a multipart part), or, [received], `Uint8List`, a response's
/// body.
final class BytesType extends DartType {
  /// The type.
  const BytesType({super.nullable = false, this.received = false});

  /// Whether it is a response's body.
  final bool received;

  @override
  DartType get asNullable => BytesType(nullable: true, received: received);

  @override
  DartType get nonNull => BytesType(received: received);

  @override
  bool operator ==(Object other) =>
      other is BytesType &&
      other.nullable == nullable &&
      other.received == received;

  @override
  int get hashCode => Object.hash(BytesType, nullable, received);
}

/// `Stream<T>`: the items of a sequential media type's content, as they
/// arrive.
final class StreamType extends DartType {
  /// The type.
  const StreamType(this.item, {super.nullable = false});

  /// The items' type; `null` for the runtime's `ServerSentEvent`.
  final DartType? item;

  @override
  DartType get asNullable => StreamType(item, nullable: true);

  @override
  DartType get nonNull => StreamType(item);

  @override
  bool operator ==(Object other) =>
      other is StreamType && other.item == item && other.nullable == nullable;

  @override
  int get hashCode => Object.hash(StreamType, item, nullable);
}

/// `List<T>`.
final class ListType extends DartType {
  /// The type.
  const ListType(this.item, {super.nullable = false});

  /// The items' type.
  final DartType item;

  @override
  DartType get asNullable => ListType(item, nullable: true);

  @override
  DartType get nonNull => ListType(item);

  @override
  bool operator ==(Object other) =>
      other is ListType && other.item == item && other.nullable == nullable;

  @override
  int get hashCode => Object.hash(6, item, nullable);
}

/// `Map<String, T>`.
final class MapType extends DartType {
  /// The type.
  const MapType(this.value, {super.nullable = false});

  /// The values' type.
  final DartType value;

  @override
  DartType get asNullable => MapType(value, nullable: true);

  @override
  DartType get nonNull => MapType(value);

  @override
  bool operator ==(Object other) =>
      other is MapType && other.value == value && other.nullable == nullable;

  @override
  int get hashCode => Object.hash(7, value, nullable);
}

/// A record `(A, B)`: an array of a fixed length whose items differ.
final class RecordType extends DartType {
  /// The type.
  const RecordType(this.items, {super.nullable = false});

  /// The items' types, by position.
  final List<DartType> items;

  @override
  DartType get asNullable => RecordType(items, nullable: true);

  @override
  DartType get nonNull => RecordType(items);

  @override
  bool operator ==(Object other) {
    if (other is! RecordType || other.nullable != nullable) return false;
    if (other.items.length != items.length) return false;
    for (var i = 0; i < items.length; i++) {
      if (other.items[i] != items[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(8, Object.hashAll(items), nullable);
}

/// A declared type: a class, enum, union or typedef.
final class RefType extends DartType {
  /// The type.
  const RefType(this.decl, {super.nullable = false});

  /// The declaration.
  final Decl decl;

  @override
  DartType get asNullable => RefType(decl, nullable: true);

  @override
  DartType get nonNull => RefType(decl);

  @override
  bool operator ==(Object other) =>
      other is RefType &&
      identical(other.decl, decl) &&
      other.nullable == nullable;

  @override
  int get hashCode => Object.hash(identityHashCode(decl), nullable);
}

/// A declaration in the models.
sealed class Decl {
  Decl(this.name, this.doc, this.at);

  /// Its Dart name: a class made for the one member a union keeps takes the
  /// union's (see `Lowering`).
  String name;

  /// Its documentation.
  Doc doc;

  /// Where its schema is, for messages and comments.
  final String at;
}

/// How a property is present.
enum Presence {
  /// Required, not nullable: `T`.
  required,

  /// Required and nullable: `T?`, the key always written.
  requiredNullable,

  /// Optional, not nullable: `T?`, absent when `null`.
  optional,

  /// Optional and nullable: `Omittable<T?>`.
  omittable,
}

/// A property of a class.
final class Field {
  /// Creates a field.
  Field({
    required this.json,
    required this.name,
    required this.type,
    required this.presence,
    this.constant,
    this.hasConstant = false,
    this.doc = Doc.none,
  });

  /// The JSON key.
  final String json;

  /// The Dart name.
  final String name;

  /// The value's type (nullable where `null` is a value).
  final DartType type;

  /// How it is present.
  final Presence presence;

  /// For a required property of one value: that value. It is no parameter
  /// of the constructor.
  final Object? constant;

  /// Whether [constant] is the property's value.
  final bool hasConstant;

  /// Its documentation.
  final Doc doc;
}

/// A class for an object schema.
final class ClassDecl extends Decl {
  /// Creates a class.
  ClassDecl(super.name, super.doc, super.at);

  /// The properties, in document order.
  final List<Field> fields = [];

  /// The type of the values of the other keys, when the schema says what
  /// they are (`additionalProperties`, `patternProperties`).
  DartType? additional;

  /// Unions it is a variant of.
  final List<UnionDecl> unions = [];

  /// What decoding checks of an object, for unions.
  DecodeShape shape = DecodeShape.any;
}

/// One value of an enum.
final class EnumValue {
  /// Creates a value.
  EnumValue(this.name, this.json);

  /// The Dart name.
  final String name;

  /// The JSON value.
  final Object? json;
}

/// An enum for a schema that lists its values.
final class EnumDecl extends Decl {
  /// Creates an enum.
  EnumDecl(super.name, super.doc, super.at, this.values, this.valueType);

  /// The values (null left out: the type is nullable instead).
  final List<EnumValue> values;

  /// The Dart type of the values' JSON (`String`, `int`, `num`, `bool`,
  /// `Object`).
  final String valueType;

  /// Unions it is a variant of.
  final List<UnionDecl> unions = [];
}

/// How a union's value is decoded to one of its variants.
final class DecodeShape {
  /// Creates a shape.
  const DecodeShape({
    this.kinds = Kind.all,
    this.required = const {},
    this.allowed,
    this.fixed = const {},
    this.literals,
    this.forbidden = const {},
  });

  /// Anything.
  static const any = DecodeShape();

  /// Keys an object must not have.
  final Set<String> forbidden;

  /// The kinds of JSON value decoded.
  final int kinds;

  /// Keys an object must have.
  final Set<String> required;

  /// Keys an object may have, when it may not have others.
  final Set<String>? allowed;

  /// Keys whose value is fixed, and the value.
  final Map<String, Object?> fixed;

  /// The values decoded, when they are listed.
  final List<Object?>? literals;

  /// Whether every value this decodes, [other] decodes too.
  bool within(DecodeShape other) {
    if (kinds & ~other.kinds != 0) return false;
    if (!required.containsAll(other.required)) return false;
    for (final entry in other.fixed.entries) {
      if (!fixed.containsKey(entry.key) ||
          !jsonEquals(fixed[entry.key], entry.value)) {
        return false;
      }
    }
    final otherAllowed = other.allowed;
    if (otherAllowed != null &&
        (allowed == null || !otherAllowed.containsAll(allowed!))) {
      return false;
    }
    for (final key in other.forbidden) {
      final mine = allowed;
      if (!forbidden.contains(key) && (mine == null || mine.contains(key))) {
        return false;
      }
    }
    final otherLiterals = other.literals;
    if (otherLiterals != null) {
      final mine = literals;
      if (mine == null) return false;
      if (!mine.every((v) => otherLiterals.any((w) => jsonEquals(v, w)))) {
        return false;
      }
    }
    return true;
  }
}

/// A variant of a union.
final class VariantDecl {
  /// Creates a variant.
  VariantDecl({
    required this.name,
    required this.type,
    required this.shape,
    required this.at,
    this.discriminatorValues = const [],
    this.direct = false,
  });

  /// The variant's name: the class, enum or union of [type] itself when
  /// [direct], a wrapper of [type] otherwise. Renamed with the union where
  /// that is (see `Lowering`).
  String name;

  /// The value's type.
  final DartType type;

  /// Whether the class, enum or union of [type] implements the union
  /// itself.
  final bool direct;

  /// What decoding checks.
  final DecodeShape shape;

  /// The values of the discriminator that name it.
  final List<String> discriminatorValues;

  /// Where its member is.
  final String at;
}

/// A sealed class for `oneOf` / `anyOf`.
final class UnionDecl extends Decl {
  /// Creates a union.
  UnionDecl(super.name, super.doc, super.at, {required this.exactlyOne});

  /// The variants, in the order of their members.
  final List<VariantDecl> variants = [];

  /// The variants in the order decoding tries them, where that is not the
  /// order of [variants] (`null`): one within another first.
  List<VariantDecl>? decodeOrder;

  /// The variants in the order decoding tries them.
  List<VariantDecl> get tried => decodeOrder ?? variants;

  /// `oneOf` rather than `anyOf`.
  bool exactlyOne;

  /// The discriminator's property, if any.
  String? discriminator;

  /// Unions it is a variant of: its variants are theirs too.
  final List<UnionDecl> unions = [];
}

/// A `typedef` for a named schema whose type is not declared
/// (`typedef Tags = List<String>;`).
final class AliasDecl extends Decl {
  /// Creates a typedef.
  AliasDecl(super.name, super.doc, super.at);

  DartType? _target;

  /// The type it names.
  DartType get target => _target!;

  set target(DartType type) => _target = type;

  /// Whether [target] is known: not yet for a typedef made for a schema
  /// reached again inside itself, while that schema is lowered.
  bool get settled => _target != null;

  /// The class that holds the schema's value, where the typedef would refer
  /// to itself: it is not declared then, and what refers to it refers to
  /// that class, by its name.
  HolderDecl? holder;

  @override
  String get name => holder?.name ?? super.name;
}

/// A class that holds the value of a schema whose `typedef` would refer to
/// itself (`final class Nested { final List<Nested> value; }`).
final class HolderDecl extends Decl {
  /// Creates a class holding a value of [value].
  HolderDecl(super.name, super.doc, super.at, this.value);

  /// The type of the value it holds, which is not nullable.
  final DartType value;
}
