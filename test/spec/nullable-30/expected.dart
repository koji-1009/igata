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

/// The null it adds is a value of the items too: with true and false, there are three, each once.
///
/// Min items: `3`
/// Unique items
typedef Flags = List<bool?>;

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

class User implements UserOrString {
  required int id;
}

/// Without type beside it, allOf and oneOf admit no null.
typedef UntypedUser = User;

class Holder {
  required User owner;
  required UserOrString either;
}

sealed class UserOrString { // oneOf
  User,
  UserOrStringString(String),
}
