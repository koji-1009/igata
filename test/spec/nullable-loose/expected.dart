/// With looseNullable, nullable adds null even next to an enum without it.
enum Closed { // or null
  a('a'),
  b('b'),
}

enum Untyped { // or null
  a('a'),
}

/// A 3.0 Schema Object has no const: it says nothing.
typedef Fixed = String?;

enum Choice { // or null
  a('a'),
}

typedef Name = String?;

class User implements Either {
  required int id;
}

/// nullable without type adds null.
typedef MaybeUser = User?;

sealed class Either { // oneOf, or null
  User,
  EitherString(String),
}

typedef Owner = User?;

typedef TypedOwner = User?;

/// Read loosely, members with nullable admit null whatever else they say, so it is in neither.
sealed class Value { // oneOf
  ValueString,
  ValueInt(int),
}

enum ValueString implements Value {
  a('a'),
}

sealed class Id { // oneOf
  IdString(String),
  IdInt(int),
}

/// The null that nullable adds to a union is met with an enum as any value is.
enum Listed { // or null
  a('a'),
}

enum ListedInline { // or null
  a('a'),
}

enum ListedBeside { // or null
  a('a'),
}

typedef Typed = String?;

class Tagged {
  required TaggedKind kind;
}

enum TaggedKind {
  b('b'),
  c('c'),
}
