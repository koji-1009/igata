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

/// Without type, maxProperties 0 asks only of objects, as the other object keywords do: the empty object, or a value of another kind.
///
/// Max properties: `0`
sealed class Untyped { // oneOf, or null
  UntypedVariant1(Map<String, Never>),
  UntypedList(List<Object?>),
  UntypedString(String),
  UntypedNum(num),
  UntypedBool(bool),
}
