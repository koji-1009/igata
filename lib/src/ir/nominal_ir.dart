/// Stage 2: Dart declarations and types.
library;

import 'semantics_ir.dart';

/// A Dart type of a value in the models.
sealed class const DartType({
  /// Whether `null` is a value of it (`T?`).
  required final bool nullable,
}) {
  /// This type, nullable.
  DartType get asNullable;

  /// This type, not nullable.
  DartType get nonNull;

  /// The type the typedefs it names stand for, nullable where one of them
  /// is; this type where it names none.
  DartType get throughAliases {
    var t = this;
    var nullable = t.nullable;
    while (t is RefType && t.decl is AliasDecl) {
      t = (t.decl as AliasDecl).target;
      nullable = nullable || t.nullable;
    }
    return nullable ? t.asNullable : t;
  }

  /// Whether it is `Never`, as written or through a typedef.
  bool get isNever => switch (throughAliases) {
    NeverType(nullable: false) => true,
    _ => false,
  };
}

/// `Object?`: any JSON value; `Object`: any but `null`.
final class const AnyType({super.nullable = true}) extends DartType {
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
final class const NeverType({super.nullable = false}) extends DartType {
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
enum Prim(
  /// The Dart type name.
  final String dart,
) {
  /// `String`.
  string('String'),

  /// `int`.
  integer('int'),

  /// `num`.
  number('num'),

  /// `double`.
  float('double'),

  /// `bool`.
  boolean('bool'),
}

/// A primitive type.
final class const PrimType(
  /// Which primitive.
  final Prim prim, {
  super.nullable = false,
}) extends DartType {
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

/// Binary content: the runtime's `IgataBinaryContent`, which a request sends (a
/// body or a multipart part), or, [received], `Uint8List`, a response's
/// body.
final class const BytesType({
  super.nullable = false,

  /// Whether it is a response's body.
  final bool received = false,
}) extends DartType {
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
final class const StreamType(
  /// The items' type; `null` for the runtime's `IgataServerSentEvent`.
  final DartType? item, {
  super.nullable = false,

  /// The headers of each item, a multipart part, by name: where it has
  /// some, an item is a record of its value (`value`) and them.
  final List<(String, DartType)> headers = const [],
}) extends DartType {
  @override
  DartType get asNullable => StreamType(item, nullable: true, headers: headers);

  @override
  DartType get nonNull => StreamType(item, headers: headers);

  @override
  bool operator ==(Object other) =>
      other is StreamType &&
      other.item == item &&
      other.nullable == nullable &&
      other.headers.length == headers.length &&
      [for (var i = 0; i < headers.length; i++) other.headers[i] == headers[i]]
          .every((same) => same);

  @override
  int get hashCode =>
      Object.hash(StreamType, item, nullable, Object.hashAll(headers));
}

/// `List<T>`.
final class const ListType(
  /// The items' type.
  final DartType item, {
  super.nullable = false,
}) extends DartType {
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
final class const MapType(
  /// The values' type.
  final DartType value, {
  super.nullable = false,
}) extends DartType {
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

/// A declared type: a class, enum, union or typedef.
final class const RefType(
  /// The declaration.
  final Decl decl, {
  super.nullable = false,
}) extends DartType {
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

/// The name of a declaration, or what one is named after. It is told when it
/// is first read, once all schemas are lowered: until then it is not known
/// what is declared, nor which union is left with one member, whose types are
/// named after the union (see `Lowering`).
final class TypeName(
  final String Function() _tell, {

  /// Tells [ofOperation], once all schemas are lowered; it is not where
  /// `null`.
  final bool Function()? _ofOperation,
}) {
  /// The name [text].
  new of(String text, {bool ofOperation = false})
    : this(() => text, ofOperation: () => ofOperation);

  /// Whether it is of an operation's own schema (a body's, a response's) or
  /// of what is inside that, and so says where in the API it is.
  late final bool ofOperation = _ofOperation?.call() ?? false;

  /// It, as Dart has it.
  late final String text = _tell();

  /// It with [word] after it.
  TypeName operator +(String word) =>
      TypeName(() => '$text$word', ofOperation: () => ofOperation);

  /// Reads it, so that it is told before those read later.
  void give() => text;
}

/// A declaration in the models.
sealed class Decl(
  /// Its name: what is declared for the one member a union is left with takes
  /// the union's (see `Lowering`).
  var TypeName typeName,

  /// Its documentation.
  var Doc doc,

  /// Where its schema is, for messages and comments.
  final String at,
) {
  /// Whether the fields of a class, or the items of a tuple's, are being
  /// lowered: what it holds is not all known yet, so it is not compared with
  /// another by that.
  bool open = false;

  /// Its Dart name.
  String get name => typeName.text;

  /// The name of what is inside it: [word] after the name it has once that is
  /// read.
  TypeName inside(String word) =>
      TypeName(() => '$name$word', ofOperation: () => typeName.ofOperation);
}

/// How a property is present.
enum Presence {
  /// Required, not nullable: `T`.
  required,

  /// Required and nullable: `T?`, the key always written.
  requiredNullable,

  /// Optional, not nullable: `T?`, absent when `null`.
  optional,

  /// Optional and nullable: `IgataOmittable<T?>`.
  omittable,
}

/// A property of a class.
final class Field({
  /// The JSON key.
  required final String json,

  /// The Dart name.
  required final String name,

  /// The value's type (nullable where `null` is a value).
  required final DartType type,

  /// How it is present.
  required final Presence presence,

  /// For a required property of one value: that value. It is no parameter
  /// of the constructor.
  final Object? constant,

  /// Whether [constant] is the property's value.
  final bool hasConstant = false,

  /// Its documentation.
  var Doc doc = Doc.none,
});

/// A class for an object schema.
final class ClassDecl(super.typeName, super.doc, super.at) extends Decl {
  /// The properties, in document order.
  final List<Field> fields = [];

  /// The keys of [fields], once it has them all (it is not [open]).
  late final Set<String> keys = {for (final f in fields) f.json};

  /// The type of the values of the other keys, when the schema says what
  /// they are (`additionalProperties`, `patternProperties`).
  DartType? additional;

  /// Unions it is a variant of.
  final List<UnionDecl> unions = [];

  /// What decoding checks of an object, for unions.
  DecodeShape shape = DecodeShape.any;
}

/// One value of an enum.
final class EnumValue(
  /// The Dart name.
  final String name,

  /// The JSON value.
  final Object? json,
);

/// An enum for a schema that lists its values.
final class EnumDecl(
  super.typeName,
  super.doc,
  super.at,

  /// The values (null left out: the type is nullable instead).
  final List<EnumValue> values,

  /// The Dart type of the values' JSON (`String`, `int`, `num`, `bool`,
  /// `Object`).
  final String valueType,
) extends Decl {
  /// Unions it is a variant of.
  final List<UnionDecl> unions = [];
}

/// How a union's value is decoded to one of its variants.
final class const DecodeShape({
  /// The kinds of JSON value decoded.
  final int kinds = Kind.all,

  /// Keys an object must have.
  final Set<String> required = const {},

  /// Keys an object may have, when it may not have others.
  final Set<String>? allowed,

  /// Keys whose value is fixed, and the value.
  final Map<String, Object?> fixed = const {},

  /// The values decoded, when they are listed.
  final List<Object?>? literals,

  /// Keys an object must not have.
  final Set<String> forbidden = const {},
}) {
  /// Anything.
  static const any = DecodeShape();

  /// This, of objects without [key].
  DecodeShape without(String key) => DecodeShape(
    kinds: kinds,
    required: required,
    allowed: allowed?.difference({key}),
    fixed: fixed,
    literals: literals,
    forbidden: {...forbidden, key},
  );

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

  /// Whether no object passes the checks of both this and [other]: they fix a
  /// key to different values, or one requires a key the other does not allow.
  bool apart(DecodeShape other) =>
      fixed.entries.any(
        (e) =>
            other.fixed.containsKey(e.key) &&
            !jsonEquals(e.value, other.fixed[e.key]),
      ) ||
      required.any(other.excludes) ||
      other.required.any(excludes);

  /// Whether an object with [key] does not pass the checks.
  bool excludes(String key) =>
      forbidden.contains(key) || !(allowed?.contains(key) ?? true);
}

/// A variant of a union.
final class VariantDecl({
  /// The name of the class that holds a value of [type]; `null` where the
  /// class, enum or union of [type] is the variant itself ([direct]).
  required final TypeName? wrapper,

  /// The value's type.
  required final DartType type,

  /// What decoding checks.
  required final DecodeShape shape,

  /// Where its member is.
  required final String at,

  /// The values of the discriminator that name it.
  final List<String> discriminatorValues = const [],

  /// Whether the discriminator's `defaultMapping` names it.
  final bool discriminatorDefault = false,
}) {
  /// Whether the class, enum or union of [type] implements the union
  /// itself.
  bool get direct => wrapper == null;

  /// The variant's name: the wrapper's, or that of the declaration of [type].
  String get name => wrapper?.text ?? (type as RefType).decl.name;
}

/// A sealed class for `oneOf` / `anyOf`.
final class UnionDecl(
  super.typeName,
  super.doc,
  super.at, {

  /// `oneOf` rather than `anyOf`.
  required final bool exactlyOne,
}) extends Decl {
  /// The variants, in the order of their members.
  final List<VariantDecl> variants = [];

  /// The variants in the order decoding tries them, where that is not the
  /// order of [variants] (`null`): one within another first.
  List<VariantDecl>? decodeOrder;

  /// The variants in the order decoding tries them.
  List<VariantDecl> get tried => decodeOrder ?? variants;

  /// The discriminator's property, if any.
  String? discriminator;

  /// Whether a value may be tried as two variants that both hold values of
  /// the union: decoding then keeps what it decoded those to, as decoding
  /// them again for each variant, at each level, would never end.
  bool keepsDecoded = false;

  /// Unions it is a variant of: its variants are theirs too.
  final List<UnionDecl> unions = [];
}

/// A `typedef` for a named schema whose type is not declared
/// (`typedef Tags = List<String>;`).
final class AliasDecl(super.typeName, super.doc, super.at) extends Decl {
  DartType? _target;

  /// The type it names.
  DartType get target => _target!;

  set target(DartType type) => _target = type;

  /// Whether [target] is known: not yet for a typedef made for a schema
  /// reached again inside itself, while that schema is lowered.
  bool get settled => _target != null;

  /// Whether it is not declared: made for a schema that has no name, only as
  /// that was reached again while it was lowered, it is written as [target].
  bool inlined = false;

  Decl? _instead;

  /// What is declared instead ([giveWayTo]), if anything is.
  Decl? get instead => _instead;

  /// Has [decl], which its schema is, declared instead: what refers to it
  /// refers to that, by the name that has.
  void giveWayTo(Decl decl) {
    _instead = decl;
    _target = RefType(decl);
  }

  @override
  String get name => _instead?.name ?? super.name;
}

/// A class for an array of a fixed length whose items differ, not a record,
/// whose `==` compares a list or map in it by identity: its fields are the
/// items, by position (`item1`, `item2`, …), and its JSON is the array.
final class TupleDecl(super.typeName, super.doc, super.at) extends Decl {
  /// The items' types, by position.
  final List<DartType> items = [];

  /// Unions it is a variant of.
  final List<UnionDecl> unions = [];
}

/// A class that holds the value of a schema whose `typedef` would refer to
/// itself (`final class Nested { final List<Nested> value; }`).
final class HolderDecl(
  super.typeName,
  super.doc,
  super.at,

  /// The type of the value it holds, which is not nullable.
  final DartType value,
) extends Decl;
