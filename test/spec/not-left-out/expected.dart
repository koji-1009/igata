/// Its one object is {}, so no object is left.
typedef EmptyObject = String;

/// Its one array is [], so no array is left.
typedef EmptyList = String;

sealed class Closed { // oneOf
  ClosedVariant1(Map<String, Never>),
  ClosedString(String),
}

/// So it is of a reference's, whose type it is not.
typedef ClosedReferred = String;

class Named {
  bool get kind => true;
}

/// A.
typedef NamedA = Named;

/// B.
typedef NamedB = Named;

class Identified {
  required Object? id;
}

/// A.
typedef IdentifiedA = Identified;

/// B.
typedef IdentifiedB = Identified;

/// Two that reach one schema leave what it does.
class Neither {
  String? name;
  absent 'id';
}

/// So by the values of a key.
class NeitherNamed {
  NeitherNamedKind? kind;
}

enum NeitherNamedKind {
  false$(false),
}

class Placed {
  required PlacedAt at;
}

class PlacedAt {
  required Object? id;
}

/// A.
typedef PlacedA = Placed;

/// B.
typedef PlacedB = Placed;

/// Objects without id among them.
class NeitherPlaced {
  NeitherPlacedAt? at;
}

class NeitherPlacedAt {
  String? name;
  absent 'id';
}

/// One that leaves more leaves what the other does.
class NeitherEither {
  String? name;
  absent 'id';
}

/// not: { not: X } is X with its bounds, but for its annotations.
///
/// Min length: `3`
typedef Bounded = String;

/// One that asks of objects what a not cannot say is ignored: id is not readOnly.
class BoundedInside {
  String? id;
}

/// Its one object is {}, as a is no key of any.
typedef ClosedToNone = String;

/// So it is where no key has a name.
typedef NamedNone = String;

/// Its one array is [], as no first item has a value.
typedef FirstNone = String;

/// [] stays where it is one of many arrays.
typedef AnyList = List<Object?>;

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
