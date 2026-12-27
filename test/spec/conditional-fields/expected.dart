/// Only then and else declare postal_code, and say no type of it: a field of any value.
class Address {
  String? country;
  /// ZIP
  ///
  /// Of Canada.
  IgataOmittable<Object?> postalCode; // 'postal_code'
}

/// In an allOf member, a map alone, too; documented by the first that states something.
class InAllOf {
  String? country;
  /// Postal
  IgataOmittable<Object?> zip;
  IgataOmittable<Object?> code;
}

class Place {
  String? country;
}

/// Beside a reference: a class of its own, with the field.
class OnRef {
  String? country;
  IgataOmittable<Object?> zip;
}

/// So beside one in an allOf.
class BesideRef {
  String? country;
  IgataOmittable<Object?> zip;
}

/// A field its target has adds nothing.
typedef SameAddress = Address;

/// So where it is ignored with a warning, whether its then is written in place, a reference or an allOf.
class ThenRef {
  String? country;
  IgataOmittable<Object?> zip;
  IgataOmittable<Object?> plus;
}

class Zip {
  required String zip;
  required Object? plus;
}

class ThenAllOf {
  String? country;
  IgataOmittable<Object?> zip;
  IgataOmittable<Object?> plus;
}

/// And the properties of each member of a oneOf, also one of false: the objects then does not apply to may have it.
class ThenOneOf {
  String? country;
  IgataOmittable<Object?> zip;
  IgataOmittable<Object?> none;
  IgataOmittable<Object?> state;
}

/// The property only if declares.
class IfOnly {
  String? v;
  IgataOmittable<Object?> kind;
}

/// The class of else has the property of if, which its objects may have with any value.
sealed class ElseHasIf { // anyOf
  ElseHasIfObject1,
  ElseHasIfObject2,
}

class ElseHasIfObject1 implements ElseHasIf {
  required String v;
  ElseHasIfObject1Kind? kind;
}

enum ElseHasIfObject1Kind {
  a('a'),
}

class ElseHasIfObject2 implements ElseHasIf {
  String? v;
  required String w;
  IgataOmittable<Object?> kind;
}

/// Read here, where kind is known: a field of its type.
class Decided {
  String get kind => 'a';
  int? size;
}

class Undecided {
  String? kind;
  IgataOmittable<Object?> size;
}

/// The if of Undecided is read, whose then does not hold; size is a field by the if here.
class StillUndecided {
  String get kind => 'b';
  bool? flag;
  IgataOmittable<Object?> size;
}

typedef UndecidedTwice = Undecided;

/// So where the two ifs are of the target.
class DecidedOnce {
  required DecidedOnceKind kind;
  IgataOmittable<Object?> size;
}

enum DecidedOnceKind {
  b('b'),
  c('c'),
}

/// No object meets if: else is read, with the property of if.
class NeverIf {
  String get kind => 'b';
  required String w;
  IgataOmittable<Object?> foo;
}

/// A member of any value stays one.
typedef Typeless = Object?;

/// maxProperties makes no case of the field.
///
/// Max properties: `2`
class AtMostTwo {
  String? a;
  String? b;
  IgataOmittable<Object?> c;
}

/// Where the required keys are as many, there is no other.
///
/// Max properties: `1`
class OneAlone {
  required String a;
  closed;
}

/// What another part says of the property is its type.
class Typed {
  String? kind;
  num? size;
}

/// Each class of a union has it.
sealed class Variants { // oneOf
  VariantsObject1,
  VariantsObject2,
}

class VariantsObject1 implements Variants {
  required String a;
  IgataOmittable<Object?> country;
  IgataOmittable<Object?> zip;
}

class VariantsObject2 implements Variants {
  required String b;
  IgataOmittable<Object?> country;
  IgataOmittable<Object?> zip;
}

/// No key that propertyNames rejects.
class Names {
  String? country;
  IgataOmittable<Object?> code;
  absent 'zip';
}

/// A class with the other keys has it already.
class Others {
  String? country;
  Map<String, Object?> additionalProperties;
}

/// The property only a dependentSchemas that asks nothing declares.
class Dependent {
  String? a;
  /// Of an a.
  IgataOmittable<Object?> extra;
}
