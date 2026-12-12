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

/// A member that admits any value is in two with each value of the others: strings, integers and null are in neither, and the values of the other kinds are left.
sealed class Anything { // oneOf
  AnythingMap(Map<String, Object?>),
  AnythingList(List<Object?>),
  AnythingNum(num),
  AnythingBool(bool),
}

/// Where no Dart type says the values the other member leaves, the member that admits any value keeps them, but null, which both admit, is in neither.
typedef LongOrNull = Object;

/// anyOf admits a value several members admit.
sealed class AnyOf { // anyOf, or null
  AnyOfString(String),
  AnyOfInt(int),
}

/// A closed member whose every value another member admits is in neither: the third admits every object of the first two, which have no extra.
class Fields {
  String? extra;
}

/// So is one closed to every key: the other admits {}.
class EmptyOrUser {
  String? login;
}

/// Also where the other says the values of several properties: every object of the first has an integer a and no b.
class Wider {
  num? a;
  String? b;
}

class Only {
  String? a;
  closed;
}

class Both {
  String? a;
  int? b;
}

/// And where they are references.
typedef OnlyOrBoth = Both;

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
