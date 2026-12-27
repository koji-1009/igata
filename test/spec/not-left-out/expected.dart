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

/// not: { not: X } is X, whatever it asks.
///
/// Min length: `3`
typedef Bounded = String;

/// Min properties: `1`
class Detail {
  /// Pattern: `^a`
  String? code;
}

/// So it is of a reference.
typedef BoundedReferred = Detail;
