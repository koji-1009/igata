typedef Name = String?;

typedef Tags = List<String?>?;

class Point { // or null
  required num x;
  IgataOmittable<num?> y;
}

enum Choice { // or null
  a('a'),
  b('b'),
}

/// nullable adds null to the type; an enum without null still keeps it out (OAS 3.0.3).
enum Closed {
  a('a'),
}

/// nullable without type takes no effect.
enum Untyped {
  a('a'),
}

/// Nor beside object keywords, which ask only of objects: without type, null is a value anyway, as any other.
sealed class UntypedObject { // oneOf, or null
  UntypedObjectObject1,
  UntypedObjectList(List<Object?>),
  UntypedObjectString(String),
  UntypedObjectNum(num),
  UntypedObjectBool(bool),
}

class UntypedObjectObject1 implements UntypedObject {
  String? a;
}

/// A 3.0 Schema Object has no const: it says nothing.
typedef Fixed = String?;

typedef NotNull = String;

typedef MaybeNotNull = NotNull;

/// null must also pass allOf.
typedef StillNotNull = NotNull;

typedef MaybePoint = Point?;

/// null that nullable adds to several oneOf members is in none of them.
sealed class Value { // oneOf
  ValueString(String),
  ValueInt(int),
  ValueStringList(List<String>),
}
