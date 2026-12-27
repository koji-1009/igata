/// Members without type constrain only the objects; null, which type admits, passes them.
sealed class Pages { // anyOf, or null
  PagesObject1,
  PagesObject2,
}

class PagesObject1 implements Pages {
  String? buildType; // 'build_type'
  required String source;
}

class PagesObject2 implements Pages {
  required String buildType; // 'build_type'
  String? source;
}

/// So do strings.
sealed class StringOrObject { // oneOf
  StringOrObjectObject1,
  StringOrObjectString(String),
}

class StringOrObjectObject1 implements StringOrObject {
  String? a;
}

/// Array keywords constrain only the arrays.
///
/// Min items: `1`
typedef ArrayOrNull = List<String>?;

/// So does contains.
typedef TaggedOrNull = List<String>?;

/// The strings that pass are those the member's string keywords admit, which leave them String.
///
/// Pattern: `^a`
sealed class TaggedOrPrefixed { // oneOf
  TaggedOrPrefixedList(List<Object?>),
  TaggedOrPrefixedString(String),
}

/// So are the integers, by its bounds, which leave them int.
///
/// Minimum: `1`
/// Maximum: `2`
sealed class TaggedOrSmall { // oneOf
  TaggedOrSmallList(List<Object?>),
  TaggedOrSmallInt(int),
}

/// Next to object keywords too.
sealed class KeyedOrEmpty { // oneOf
  KeyedOrEmptyObject1,
  KeyedOrEmptyString(String),
  KeyedOrEmptyObject2,
}

class KeyedOrEmptyObject1 implements KeyedOrEmpty {
  required Object? a;
  absent 'b';
}

class KeyedOrEmptyObject2 implements KeyedOrEmpty {
  required Object? b;
  absent 'a';
}

/// A member whose members too are without type constrains only the objects.
///
/// Min properties: `1`
class NestedOrNull { // or null
  required Object? a;
}

/// The strings that pass are those its members' string keywords admit too, which leave them String.
///
/// Max length: `0`
sealed class NestedOrEmpty { // oneOf
  NestedOrEmptyObject1,
  NestedOrEmptyString(String),
}

class NestedOrEmptyObject1 implements NestedOrEmpty {
  required Object? a;
}

/// Those one of its anyOf members admits.
sealed class EitherOrEmpty { // anyOf
  EitherOrEmptyObject1,
  EitherOrEmptyString(String),
  EitherOrEmptyObject2,
}

class EitherOrEmptyObject1 implements EitherOrEmpty {
  required Object? a;
}

class EitherOrEmptyObject2 implements EitherOrEmpty {
  required Object? b;
}

/// Those one of its oneOf members admits; null passes both, so neither.
sealed class OneOrEmpty { // oneOf
  OneOrEmptyObject1,
  OneOrEmptyString(String),
  OneOrEmptyObject2,
}

class OneOrEmptyObject1 implements OneOrEmpty {
  required Object? a;
  absent 'b';
}

class OneOrEmptyObject2 implements OneOrEmpty {
  required Object? b;
  absent 'a';
}

/// A type in a member's member constrains every value.
class NestedTyped {
  required Object? a;
}

/// A not in the member rejects the strings it says.
class NotString {
  required Object? a;
}

/// not: { required } rejects null, which required admits.
class NotKeyed {
  required Object? b;
  absent 'a';
}

/// not: { const } is ignored, with a warning: Dart cannot leave the string it lists out of String.
///
/// Pattern: `^(a|b)$`
sealed class NotListed { // oneOf
  NotListedObject1,
  NotListedString(String),
}

class NotListedObject1 implements NotListed {
  required Object? k;
}

/// But it leaves out the one string the member admits: no string is left, with no warning.
class NotEmpty {
  required Object? k;
}

/// A not that no Dart type says of the objects is ignored for them, with a warning; it rejects null, which passes minProperties.
class NotUnread {
  required Object? a;
}

/// The member's if / then / else holds for the strings too: if admits every string, so then holds for it, which leaves them String.
sealed class IfInMember { // oneOf
  IfInMemberObject1,
  IfInMemberString(String),
}

class IfInMemberObject1 implements IfInMember {
  IgataOmittable<Object?> b;
  required Object? a;
}

/// Every string has the keys if asks of objects only, so no else holds for it.
sealed class IfElseInMember { // oneOf
  IfElseInMemberObject1,
  IfElseInMemberString(String),
}

class IfElseInMemberObject1 implements IfElseInMember {
  IgataOmittable<Object?> b;
  IgataOmittable<Object?> c;
  required Object? a;
}

/// Parts that only bound counts and patterns read as nothing, with no warning: a string is String.
sealed class UnsaidElseInMember { // oneOf
  UnsaidElseInMemberObject1,
  UnsaidElseInMemberString(String),
}

class UnsaidElseInMemberObject1 implements UnsaidElseInMember {
  required Object? a;
}

/// Min properties: `1`
typedef Keys = Object?;

sealed class Keyed { // oneOf, or null
  KeyedObject1,
  KeyedList(List<Object?>),
  KeyedString(String),
  KeyedNum(num),
  KeyedBool(bool),
}

class KeyedObject1 implements Keyed {
  required Object? a;
}

/// A $ref in the member is read as the schema it reaches.
class RefInMember { // or null
  required Object? a;
}

/// So is a $ref member.
class RefMember { // or null
  required Object? a;
}

/// And a $ref next to type, whose target applies as a member does.
class RefBeside { // or null
  required Object? a;
}

class Cat {
  String? kind;
}

/// A $ref to a schema with a type constrains every value.
typedef RefTyped = Cat;

/// true admits every value.
class TrueInMember { // or null
  required Object? a;
}

/// false admits none.
typedef FalseInMember = Never;

/// dependentRequired, dependentSchemas and propertyNames constrain only the objects.
sealed class PairOrNull { // anyOf, or null
  PairOrNullVariant1(Map<String, Never>),
  PairOrNullObject2,
}

class PairOrNullObject2 implements PairOrNull {
  required String a;
  required String b;
  closed;
}

/// A member with a type of its own constrains every value.
class Typed {
  required Object? a;
}

/// Without other types, nothing passes but objects.
class OnlyObject {
  required Object? a;
}

/// The numbers pass the member as its keywords for numbers say, which leave them num.
///
/// Minimum: `0`
/// Maximum: `1`
/// Multiple of: `0.5`
sealed class StepOrObject { // oneOf
  StepOrObjectObject1,
  StepOrObjectNum(num),
}

class StepOrObjectObject1 implements StepOrObject {
  required Object? a;
}

/// The strings pass the member but the one its not lists, which Dart cannot leave out of String: ignored, with a warning.
sealed class NotX { // oneOf
  NotXObject1,
  NotXString(String),
}

class NotXObject1 implements NotX {
  required Object? a;
}

/// Pattern: `^a`
typedef Prefixed = Object?;

/// Without type, the keywords of the schemas its members reach ask only of their kinds: what Keyed admits, of strings by a pattern no Dart type says.
typedef KeyedOrPrefixed = Keyed?;

/// So do the keywords next to a $ref: what Keyed admits, of arrays by a length no Dart type says.
///
/// Min items: `1`
typedef KeyedOrSized = Keyed?;

/// The kinds are those every member's type names.
///
/// Min items: `1`
sealed class MeetTypes { // oneOf
  MeetTypesList(List<Object?>),
  MeetTypesString(String),
}

/// integer is within number.
///
/// Min items: `1`
sealed class IntegerWithinNumber { // oneOf
  IntegerWithinNumberList(List<Object?>),
  IntegerWithinNumberInt(int),
}

/// An object meets only the object members of a union.
class ObjectOrString {
  String? a;
  String? kind;
}
