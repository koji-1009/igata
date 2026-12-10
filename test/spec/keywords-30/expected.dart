/// A 3.0 Schema Object has no const: it says nothing.
typedef Code = String;

/// A schema with keywords 3.0 does not define is still the one a $ref reaches: code is Code.
class Holder {
  Code? code;
  String? kind;
}

/// A $ref into it reaches the schema in it as 3.0 reads it.
typedef Kind = String;

/// Nor in members.
sealed class Either { // oneOf
  EitherString(String),
  EitherInt(int),
}

/// not: { const } is not: {}, which admits no value.
typedef Nothing = Never;

/// Nor in members' properties: without const both members admit every object, so oneOf admits none.
typedef OneOfKinds = Never;

/// Nor do the array keywords 3.0 does not define.
typedef List2 = List<String>;

/// Nor the object keywords.
class Map2 {
  String? id;
}

/// Nor $id: the $ref inside resolves against the document.
class Ided {
  Code? code;
}

/// Nor for a $ref a pointer into it reaches.
typedef IdedCode = Code;

/// Nor in another file.
class Thing {
  String? id;
  Code? code;
}
