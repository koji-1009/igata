enum Kind {
  a('a'),
  b('b'),
  c('c'),
}

/// Object keywords alone, dependentRequired among them, let the strings type names pass; the objects are a class with a and b, and one without a.
sealed class ByKeyOrString { // oneOf
  ByKeyOrStringObject1,
  ByKeyOrStringString(String),
}

sealed class ByKeyOrStringObject1 implements ByKeyOrString { // oneOf
  ByKeyOrStringObject1Object1,
  ByKeyOrStringObject1Object2,
}

class ByKeyOrStringObject1Object1 implements ByKeyOrStringObject1 {
  required String a;
  required String b;
}

class ByKeyOrStringObject1Object2 implements ByKeyOrStringObject1 {
  String? b;
  absent 'a';
}

/// The strings stay String though then bounds their length; the objects are a class with a and b, and one without a.
sealed class ByKeyOrEmpty { // oneOf
  ByKeyOrEmptyObject1,
  ByKeyOrEmptyString(String),
}

sealed class ByKeyOrEmptyObject1 implements ByKeyOrEmpty { // oneOf
  ByKeyOrEmptyObject1Object1,
  ByKeyOrEmptyObject1Object2,
}

class ByKeyOrEmptyObject1Object1 implements ByKeyOrEmptyObject1 {
  required String a;
  required String b;
}

class ByKeyOrEmptyObject1Object2 implements ByKeyOrEmptyObject1 {
  String? b;
  absent 'a';
}

/// Each member's if reads the values the schema declares, through a $ref too.
class InAllOf {
  String get kind => 'c';
  String? x;
  required String y;
}

/// if: { type } fails for the other kinds, and a property's type for its others.
sealed class ByType { // oneOf, or null
  ByTypeString,
  ByTypeObject2,
}

enum ByTypeString implements ByType {
  s('s'),
}

class ByTypeObject2 implements ByType {
  ByTypeObject2N? n;
}

sealed class ByTypeObject2N { // oneOf
  ByTypeObject2NInt,
  ByTypeObject2NString(String),
}

enum ByTypeObject2NInt implements ByTypeObject2N {
  $1(1),
}

/// A string is of then alone, though else by itself admits it too.
sealed class DateOrRange { // oneOf
  DateOrRangeString(String),
  DateOrRangeObject2,
}

class DateOrRangeObject2 implements DateOrRange {
  required String start;
}

/// A string is of then alone, though every string passes if.
enum WordOrOne {
  a('a'),
  $1(1),
}

/// if without then and else asks nothing.
typedef Nothing = Map<String, Object?>;

/// An if on a property of any string is ignored, with a warning.
class Open {
  String? kind;
  IgataOmittable<Object?> x;
}

/// then without if asks nothing, with no warning.
class ThenAlone {
  String? x;
}

/// A $ref in an if / then that is ignored is resolved, wherever it points.
class OpenRef {
  String? kind;
}
