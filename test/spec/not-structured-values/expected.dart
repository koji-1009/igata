/// not of an object leaves the object type, which admits others: not is ignored, with a warning.
class NotObject {
  String? a;
}

/// Each kind stays.
sealed class NotObjectOrString { // oneOf
  NotObjectOrStringObject1,
  NotObjectOrStringString(String),
}

class NotObjectOrStringObject1 implements NotObjectOrString {
  String? a;
}

/// An object type of the keys it requires only, with one value each, admits other keys too: it is no one value, and stays, with a warning.
class NotOpenObject {
  String get a => 'x';
}

/// A property that admits no value admits no object with it: not leaves out nothing, without a warning.
class NotForbiddenKey {
  String? b;
  absent 'a';
}

/// An object type whose keys are optional admits the empty object.
class NotEmptyOptional {
  String? a;
}

/// A listed value not leaves out goes; a member that requires a key does not admit it, so there is no warning.
sealed class ListedBesideRequired { // anyOf
  ListedBesideRequiredObject1,
  ListedBesideRequiredString,
}

class ListedBesideRequiredObject1 implements ListedBesideRequired {
  required String a;
}

enum ListedBesideRequiredString implements ListedBesideRequired {
  b('b'),
}

/// Nor does an object met with a reference admit a string.
sealed class ListedBesideIntersection { // anyOf
  ListedBesideIntersectionObject1,
  ListedBesideIntersectionString,
}

class ListedBesideIntersectionObject1 implements ListedBesideIntersection {
  String? name;
  String? id;
}

enum ListedBesideIntersectionString implements ListedBesideIntersection {
  b('b'),
}

/// Nor does an array of one item admit a value of another kind or length: the list admits [] only by its length, which is not typed.
sealed class ListedBesideTuple { // anyOf
  ListedBesideTupleStringList(List<String>),
  ListedBesideTupleString,
}

enum ListedBesideTupleString implements ListedBesideTuple {
  b('b'),
}

/// Nor a reference to a component whose type names another kind.
sealed class ListedBesideRef { // anyOf
  Base,
  ListedBesideRefString,
}

class Base implements ListedBesideRef {
  String? id;
}

enum ListedBesideRefString implements ListedBesideRef {
  b('b'),
}

/// A map admits the empty object too: not is ignored, with a warning.
typedef NotEmptyObject = Map<String, String>;

/// So does a list the empty array is short enough for.
///
/// Max items: `2`
typedef NotEmptyArray = List<String>;

/// A tuple of strings admits ["a", "b"] too: not is ignored, with a warning.
///
/// Min items: `2`
class NotPair(String item1, String item2);

/// An object enum lists is left out, without a warning.
enum NotListedObject {
  value1(<String, Object?>{'a': 'y'}),
}

/// Objects are the same value whatever the order of their keys and however their numbers are written.
enum NotObjectByValue {
  value1(<String, Object?>{'a': 'z'}),
}

/// A number is its value, however it is written.
enum NotNumberText {
  y('y'),
}

enum NotLongListed {
  value1(<Object?>[1]),
}

enum NotListedKind {
  value1(<String, Object?>{'a': 'y'}),
}

/// Its one object is {}, so no object is left.
typedef OnlyEmptyObject = String;

/// Its one array is [], so no array is left.
typedef OnlyEmptyArray = String;

sealed class Closed { // oneOf
  ClosedVariant1(Map<String, Never>),
  ClosedString(String),
}

/// So it is of a reference's, whose type it is not.
typedef ClosedReferred = String;

/// Its one object is {}, as a is no key of any.
typedef ClosedToNone = String;

/// So it is where no key has a name.
typedef NamedNone = String;

/// Its one array is [], as no first item has a value.
typedef FirstNone = String;

/// [] stays where it is one of many arrays: not is ignored, with a warning.
typedef AnyArray = List<Object?>;
