/// not const null leaves every other kind, as not type null does.
typedef NotNull = Object;

/// An if of a property's const null rejects its strings: a class where p is null and x is required, and one where p is a string.
sealed class IfNull { // oneOf
  IfNullObject1,
  IfNullObject2,
}

class IfNullObject1 implements IfNull {
  required Null p;
  required String x;
}

class IfNullObject2 implements IfNull {
  required String p;
  String? x;
}

/// A type of booleans and null lists its values, so if const true rejects false and null: a class where on is true and x is required, and one where on is false or null.
sealed class IfTrue { // oneOf
  IfTrueObject1,
  IfTrueObject2,
}

class IfTrueObject1 implements IfTrue {
  bool get on => true;
  required String x;
}

class IfTrueObject2 implements IfTrue {
  required IfTrueObject2On? on;
  String? x;
}

enum IfTrueObject2On {
  false$(false),
}

/// oneOf members that each list values list them together: an if on them asks x for a and y for b, a class each.
sealed class Described { // oneOf
  DescribedObject1,
  DescribedObject2,
}

class DescribedObject1 implements Described {
  /// The first.
  String get kind => 'a';
  required String x;
  String? y;
}

class DescribedObject2 implements Described {
  /// The second.
  String get kind => 'b';
  String? x;
  required String y;
}

/// Where a member lists no values, none are listed: an if on any string is ignored, with a warning.
class DescribedOpen {
  String? kind;
  String? x;
}

enum DescribedItemsItem {
  b('b'),
  c('c'),
}

/// anyOf members that each list values list them too: maxContains 0 leaves out the value contains matches.
typedef DescribedItems = List<DescribedItemsItem>;

/// not of values with other keywords leaves out the values they admit.
enum NotTyped {
  b('b'),
  $1(1),
}

/// not is decided on each listed value with all its keywords: a is shorter than 2, so not admits neither, and both stay.
enum NotUndecided {
  a('a'),
  b('b'),
}

/// propertyNames of any string but some makes those keys none.
class NamesLeftOut {
  Map<String, String> additionalProperties;
  absent 'id';
  absent 'type';
}

/// A property it leaves out is none too, with type string beside not.
class NameLeftOut {
  String? name;
  absent 'id';
}

/// A not of more than values is read as any propertyNames is.
typedef NamesAndMore = Map<String, String>;

/// One required admits no object.
typedef RequiredLeftOut = Never;

/// A not no Dart type says is decided on each listed value: dependentRequired admits the second and third, so the first is left.
enum NotDependent {
  value1(<String, Object?>{'a': 1}),
}

/// uniqueItems admits [1, 2]: [1, 1] is left.
enum NotUnique {
  value1(<Object?>[1, 1]),
}
