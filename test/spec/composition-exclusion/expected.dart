/// null two oneOf members admit is in neither.
sealed class NullTwice { // oneOf
  NullTwiceString(String),
  NullTwiceInt(int),
  NullTwiceStringList(List<String>),
}

/// null one member admits stays.
sealed class NullOnce { // oneOf, or null
  NullOnceString(String),
  NullOnceInt(int),
}

/// A value two members list is in neither.
enum Literals {
  a('a'),
  c('c'),
}

/// Only where each member admits it: the second admits no a, as its if / then says.
enum Unsaid {
  a('a'),
  b('b'),
}

/// Dart has no type for the strings but one: String.
typedef ByKind = String;

/// Booleans and numbers two members list are in neither.
enum Booleans {
  $1(1),
  $2(2),
}

/// boolean is true or false, so it leaves out a false another member lists.
enum FalseTwice {
  true$(true),
}

/// An integer type admits the whole numbers by its kind, not 1.5.
sealed class Integers { // oneOf
  IntegersInt(int),
  IntegersString,
}

enum IntegersString implements Integers {
  x('x'),
}

/// A member that admits any value admits null by its kind.
typedef Anything = Object;

/// anyOf admits a value several members admit.
sealed class AnyOf { // anyOf, or null
  AnyOfString(String),
  AnyOfInt(int),
}

/// A closed member admits no key another member has.
sealed class Fields { // oneOf
  FieldsObject1,
  FieldsObject2,
  FieldsObject3,
}

class FieldsObject1 implements Fields {
  required int issueFieldId; // 'issue_field_id'
  closed;
}

class FieldsObject2 implements Fields {
  required String name;
  required String dataType; // 'data_type'
  closed;
}

class FieldsObject3 implements Fields {
  String? extra;
}

/// A closed member without properties already admits no key.
sealed class EmptyOrUser { // oneOf
  EmptyOrUserVariant1(Map<String, Never>),
  EmptyOrUserObject2,
}

class EmptyOrUserObject2 implements EmptyOrUser {
  String? login;
}

/// Nor does a closed object without properties.
typedef EmptyOver = Map<String, Never>;

/// In anyOf too.
sealed class ClosedAnyOf { // anyOf
  Closed,
  ClosedAnyOfObject2,
}

class Closed implements ClosedAnyOf {
  String? a;
  closed;
}

class ClosedAnyOfObject2 implements ClosedAnyOf {
  String? b;
}

/// A closed object admits no key its members have but it does not.
class ClosedOver {
  String? a;
  closed;
}

class Cat {
  required String kind;
}

/// A key the $ref next to it requires is one it does not admit.
typedef ClosedRef = Never;

/// Nor one a nested allOf member requires.
typedef Nested = Never;
