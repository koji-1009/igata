/// Where a is there, so is b: a class with both, and one without a.
sealed class ByKey { // oneOf
  ByKeyObject1,
  ByKeyObject2,
}

class ByKeyObject1 implements ByKey {
  required String a;
  required String b;
}

class ByKeyObject2 implements ByKey {
  String? b;
  absent 'a';
}

/// x is required for kind a and y for kind b: a class for each, told apart by kind.
sealed class ByValue { // oneOf
  ByValueObject1,
  ByValueObject2,
}

class ByValueObject1 implements ByValue {
  String get kind => 'a';
  required String x;
  String? y;
}

class ByValueObject2 implements ByValue {
  String get kind => 'b';
  String? x;
  required String y;
}

/// then and else name and document their classes.
sealed class Titled { // oneOf
  TitledPaired,
  TitledSingle,
}

/// Paired
///
/// With a, b too.
class TitledPaired implements Titled {
  required String a;
  required String b;
  String? c;
}

/// Single
class TitledSingle implements Titled {
  String? b;
  required String c;
  absent 'a';
}

/// null passes if, which asks only of objects.
sealed class Nullable { // oneOf, or null
  NullableObject1,
  NullableObject2,
}

class NullableObject1 implements Nullable {
  required String a;
  required String b;
}

class NullableObject2 implements Nullable {
  String? b;
  absent 'a';
}

sealed class Closed { // oneOf
  ClosedObject1,
  ClosedObject2,
}

class ClosedObject1 implements Closed {
  required String a;
  required String b;
  closed;
}

class ClosedObject2 implements Closed {
  String? b;
  absent 'a';
  closed;
}

/// No Dart type says the strings but a: else is read for every value, with a warning, if and then's class first.
sealed class EveryValue { // anyOf
  EveryValueObject1,
  EveryValueObject2,
}

class EveryValueObject1 implements EveryValue {
  String get kind => 'a';
  required String x;
  String? y;
}

class EveryValueObject2 implements EveryValue {
  required String kind;
  String? x;
  required String y;
}

/// An if of anyOf rejects the objects without a and b; the other side is a union of its own.
sealed class Either { // oneOf
  EitherObject1,
  EitherObject2,
}

sealed class EitherObject1 implements Either { // anyOf
  EitherObject1Object1,
  EitherObject1Object2,
}

class EitherObject1Object1 implements EitherObject1 {
  required String a;
  String? b;
  required String c;
}

class EitherObject1Object2 implements EitherObject1 {
  String? a;
  required String b;
  required String c;
}

class EitherObject2 implements Either {
  String? c;
  absent 'a';
  absent 'b';
}

/// An allOf member's if / then / else is read with the schema's keywords.
sealed class InAllOf { // oneOf
  InAllOfObject1,
  InAllOfObject2,
}

class InAllOfObject1 implements InAllOf {
  required String a;
  required String b;
}

class InAllOfObject2 implements InAllOf {
  String? b;
  absent 'a';
}
