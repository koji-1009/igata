/// Max properties: `0`
typedef Empty = Map<String, Never>;

/// Max properties: `0`
typedef EmptyDeclared = Map<String, Never>;

typedef EmptyRequired = Never;

class Path implements Conditions {
  required String path;
}

sealed class Conditions { // oneOf
  ConditionsEmpty(Empty),
  Path,
}

/// Max properties: `1`
typedef OneKey = Map<String, Object?>;

/// Without type, maxProperties 0 is an object keyword like the others: the empty object.
///
/// Max properties: `0`
typedef Untyped = Map<String, Never>;
