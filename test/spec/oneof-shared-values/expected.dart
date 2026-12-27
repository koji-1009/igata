/// A value two members list is in neither.
enum Literals {
  a('a'),
  c('c'),
}

/// Numbers are compared by value: 1 and 1.0 are one value.
enum Numbers {
  $2(2),
  $3(3),
}

/// So are booleans two members list.
enum Booleans {
  $1(1),
  $2(2),
}

/// Only where each member admits it: the second admits no a, as its if / then says.
enum Unsaid {
  a('a'),
  b('b'),
}

/// Dart has no type for the strings but one: String.
typedef ByKind = String;

/// boolean is true or false, so it leaves out a false another member lists.
enum FalseTwice {
  true$(true),
}

/// Of more kinds too: null, which one member admits, stays.
enum Toggle { // or null
  false$(false),
  auto('auto'),
}

/// true in one member and false in another are boolean.
typedef OnOff = bool;

/// An integer type admits the whole numbers by its kind, not 1.5.
sealed class Integers { // oneOf
  IntegersInt(int),
  IntegersString,
}

enum IntegersString implements Integers {
  x('x'),
}

/// And 1, which integer admits: a is left.
sealed class ByType { // oneOf
  ByTypeInt(int),
  ByTypeString,
}

enum ByTypeString implements ByType {
  a('a'),
}

/// Of the values the schema lists, one two members admit by their keywords is in neither: a is no longer than 1 and starts with a.
enum ByLength {
  b('b'),
}

/// One a member lists among values of several kinds and another admits by its keywords: a is in neither.
sealed class ByOneLength { // oneOf
  ByOneLengthString(String),
  ByOneLengthVariant2,
}

enum ByOneLengthVariant2 implements ByOneLength {
  bb('bb'),
  $1(1),
}

/// One both list, where minItems lets it pass the second.
enum ByItems {
  x('x'),
  y('y'),
}

/// And where required and properties let it pass.
enum ByKeys {
  x('x'),
  y('y'),
}

/// A value a member of a member lists is left out of it.
sealed class Size { // anyOf
  SizeString,
  SizeInt(int),
}

enum SizeString implements Size {
  large('large'),
}

/// One left without values is not there.
typedef Limit = int;

/// Where two members admit every value there is, there is none.
typedef AllShared = Never;

/// null two members admit is in neither.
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

/// anyOf admits a value several members admit.
sealed class NullInAnyOf { // anyOf, or null
  NullInAnyOfString(String),
  NullInAnyOfInt(int),
}
