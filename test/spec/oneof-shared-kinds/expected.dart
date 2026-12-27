/// true is of two members, so of a member of other kinds too, false is left.
sealed class OneBoolean { // oneOf
  OneBooleanString(String),
  OneBooleanBool,
}

enum OneBooleanBool implements OneBoolean {
  false$(false),
}

sealed class Flag { // oneOf
  FlagString(String),
  FlagBool(bool),
}

/// So it is of a reference's.
sealed class ReferredBoolean { // oneOf
  ReferredBooleanString(String),
  ReferredBooleanBool,
}

enum ReferredBooleanBool implements ReferredBoolean {
  false$(false),
}

/// A kind both members admit every value of is in neither: every integer is.
sealed class Counts { // oneOf
  CountsBool(bool),
  CountsList(List<Object?>),
}

/// No Dart type says the numbers without the integers.
sealed class Fractions { // oneOf
  FractionsBool(bool),
  FractionsString(String),
  FractionsNum(num),
}

/// The second admits every string and integer too: no string is left, and the numbers stay.
///
/// Min items: `2`
sealed class Integers { // oneOf, or null
  IntegersMap(Map<String, Object?>),
  IntegersList(List<Object?>),
  IntegersNum(num),
  IntegersBool(bool),
}

/// additionalProperties: true asks nothing, so the second admits every object, and those with an id are of two.
class OpenObjects {
  Map<String, Object?> additionalProperties;
  absent 'id';
}

/// Nor does items: {}.
typedef OpenLists = List<Never>;

/// A keyword of strings asks nothing of the integers both members admit.
class LongName {
  required Object? a;
}

/// Nor a not of strings of the numbers.
sealed class NotOther { // oneOf, or null
  NotOtherString(String),
  NotOtherObject2,
  NotOtherList(List<Object?>),
  NotOtherBool(bool),
}

class NotOtherObject2 implements NotOther {
  required Object? a;
}

/// A not that leaves some of the strings out does ask.
sealed class NotLong { // oneOf
  NotLongString(String),
  NotLongList(List<Object?>),
}

/// The if of an object leaves every string as it is.
typedef IfMember = List<Object?>;

/// So does one of strings whose then and else both admit every one.
typedef IfLong = List<Object?>;

/// A member that is a oneOf admits what one member of it admits.
typedef OneInOne = List<Object?>;

/// Not what two members of it admit.
typedef TwoInOne = String;

class Circle implements CircleOrPair {
  String get kind => 'circle';
  required num radius;
}

/// Min items: `2`
class Pair(String item1, int item2) implements CircleOrPair;

sealed class CircleOrPair { // oneOf
  Circle,
  Pair,
}

/// A pair is of both members, as the keys beside each reference ask nothing of it.
sealed class FindPair { // oneOf
  FindPairObject1,
  FindPairObject2,
}

class FindPairObject1 implements FindPair {
  String get kind => 'circle';
  required num radius;
  required Object? id;
  absent 'name';
}

class FindPairObject2 implements FindPair {
  String get kind => 'circle';
  required num radius;
  required Object? name;
  absent 'id';
}
