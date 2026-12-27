/// not: { not: X } is X: only null.
typedef NullOnly = Null;

/// The kinds a type list names.
typedef Kinds = String?;

/// A type JSON Schema does not have says nothing.
typedef AnyKind = String;

/// The values enum lists.
enum Named {
  a('a'),
  b('b'),
}

/// The value const names.
enum One {
  $1(1),
}

/// The objects with the keys required lists.
class Required {
  required String a;
}

/// Values of other kinds pass required.
sealed class Present { // oneOf
  PresentObject1,
  PresentString(String),
}

class PresentObject1 implements Present {
  required Object? a;
}

/// What each keyword of X admits.
enum Both {
  a('a'),
}

/// not: { not: {} } admits every value.
typedef Anything = String;

/// As does not: { not: true }.
typedef AnythingTrue = String;

/// not: { not: false } admits none.
typedef Nothing = Never;

/// not: { not: { not: X } } is not: X.
typedef Triple = String;

/// Its enum leaves out the values it lists.
enum TripleEnum {
  a('a'),
  c('c'),
}

/// With a warning on a value a kind admits.
sealed class TriplePartly { // oneOf
  TriplePartlyString(String),
  TriplePartlyBool,
}

enum TriplePartlyBool implements TriplePartly {
  false$(false),
}

/// An X of other keywords is read too.
///
/// Max length: `1`
typedef Other = String;

/// if: { not: X } does not admit what X admits.
typedef IfNot = String?;

/// An if: { not: X } whose parts are one Dart type is read, whatever X: String, with no warning.
typedef IfNotOther = String;

/// Parts that differ by which key is required are a class each.
sealed class IfNotProperty { // oneOf
  IfNotPropertyObject1,
  IfNotPropertyObject2,
}

class IfNotPropertyObject1 implements IfNotProperty {
  String get kind => 'a';
  required String x;
  String? y;
}

class IfNotPropertyObject2 implements IfNotProperty {
  String get kind => 'b';
  String? x;
  required String y;
}

/// Parts that differ only by a property's kind give it both: a union.
class IfNotKind {
  required StringOrNum v;
}

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// contains: { not: { not: X } } is contains: X.
typedef ContainsNoString = List<num>;

enum ContainsNoAItem {
  b('b'),
  c('c'),
}

/// As read for the values items lists.
typedef ContainsNoA = List<ContainsNoAItem>;

typedef Tags = List<String>;

/// A not: { not: X } that admits arrays only is an array.
///
/// Max items: `1`
typedef OneTag = Tags;

enum Pair {
  value1(<Object?>['a', 'b']),
}

/// A const array.
typedef AtPair = Pair;

enum Corners {
  value1(<Object?>[0, 0]),
  value2(<Object?>[1, 1]),
}

/// Several.
typedef AtCorner = Corners;

/// not: { not: X } is X with its bounds, but for its annotations.
///
/// Min length: `3`
typedef Bounded = String;

/// One that asks of objects what a not cannot say is ignored: id is not readOnly.
class BoundedInside {
  String? id;
}

/// The a of a not is not evaluated, so no object has it.
class Unevaluated {
  String? b;
  closed;
}

/// One that a pattern matches is evaluated.
class EvaluatedByPattern {
  String? a;
  String? b;
  Map<String, StringOrBool> additionalProperties;
}

sealed class StringOrBool { // oneOf
  StringOrBoolString(String),
  StringOrBoolBool(bool),
}

/// Or it is what both say.
class UnevaluatedTyped {
  String? a;
  String? b;
  Map<String, StringOrInt> additionalProperties;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}
