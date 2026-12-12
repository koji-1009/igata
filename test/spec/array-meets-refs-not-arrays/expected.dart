typedef Named = Map<String, Object?>?;

/// maxItems beside a reference to a schema that names no arrays adds nothing: the reference stays, and its warning comes where the reference reaches it.
typedef OneNamed = Named;

enum OneRetypedItem {
  a('a'),
}

/// Beside a reference to a $ref beside type: array, maxItems makes the array one item, which contains says: ["a"].
///
/// Max items: `1`
typedef OneRetyped = List<OneRetypedItem>;

enum OneRetypedOrNullItem {
  a('a'),
}

/// So among the members of a union.
///
/// Max items: `1`
typedef OneRetypedOrNull = List<OneRetypedOrNullItem>?;

typedef Retyped = List<String>;

typedef RetypedOrNull = Retyped?;

typedef Counts = List<String>;

/// Any value.
typedef Base = Object?;
