sealed class Value { // oneOf
  ValueObject1,
  ValueString(String),
}

class ValueObject1 implements Value {
  num? x;
}

sealed class Code { // oneOf
  CodeObject1,
  CodeString,
}

class CodeObject1 implements Code {
  num? x;
}

enum CodeString implements Code {
  s('s'),
}

class Maybe { // or null
  num? x;
}

/// A reference of several kinds met with an object is the object of both: a class of their properties.
class OnlyObjects {
  String? y;
  num? x;
}

/// Met with a string, it is its strings.
enum OnlyStrings {
  s('s'),
}

typedef ValueOrNull = Value?;

/// The references in what is written out are written out in turn.
class Twice {
  String? y;
  num? x;
}

/// null met with an object admits nothing, so only the object is left.
class Kept {
  String? y;
  num? x;
}

/// A reference of several kinds beside an object in an allOf is the object of both too.
class Extended {
  String? y;
  num? x;
}

/// And beside a string or null: only its string meets them.
typedef OrNull = String;

/// Annotations only: any value.
typedef Meta = Object?;

/// Beside a schema that admits any value it stays a reference.
typedef Annotated = Value;
