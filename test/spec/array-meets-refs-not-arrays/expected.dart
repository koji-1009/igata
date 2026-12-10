typedef Named = Map<String, Object?>?;

/// maxItems beside a reference to a schema that names no arrays adds nothing: the reference stays, and its warning comes where the reference reaches it.
typedef OneNamed = Named;

typedef Retyped = List<String>;

/// Nor beside a reference to a $ref beside type: array, whose warning comes where the reference reaches it too.
///
/// Max items: `1`
typedef OneRetyped = Retyped;

typedef RetypedOrNull = Retyped?;

/// Nor among the members of a union.
///
/// Max items: `1`
typedef OneRetypedOrNull = RetypedOrNull;

typedef Counts = List<String>;

/// Any value.
typedef Base = Object?;
