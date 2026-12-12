/// not anyOf leaves what each member's not leaves: the objects with neither key.
class Neither {
  Map<String, Object?> additionalProperties;
  absent 'a';
  absent 'b';
}

/// Without type too: values of the other kinds pass required, so they fail not.
class NeitherTypeless {
  Map<String, Object?> additionalProperties;
  absent 'a';
  absent 'b';
}

/// Each member's not of type leaves the other kinds.
typedef OtherKinds = num;

/// A member's not is what it admits.
typedef NotNotMember = String;

/// A member that admits every value leaves none.
typedef AnyMemberAll = Never;

/// A member whose not has no type has none for the whole: not is ignored, with a warning.
typedef Unsaid = String;

/// not minItems leaves the shorter arrays.
typedef Empty = List<Never>;

/// not maxItems leaves the longer ones: their length is not typed.
typedef Long = List<String>;

/// A not of several keywords leaves what any of them leaves.
sealed class WithoutA { // oneOf
  WithoutAObject1,
  WithoutAString(String),
}

class WithoutAObject1 implements WithoutA {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// not properties leaves the objects with a property of a value the schema declares and it rejects.
class OtherKind {
  OtherKindKind? kind;
}

enum OtherKindKind {
  b('b'),
  c('c'),
}

/// not allOf leaves the objects without a or without b, which Dart has no type for: not is ignored, with a warning.
class NotBoth {
  String? a;
  String? b;
}

/// not oneOf leaves the objects with neither key or both, which Dart has no type for either: ignored, with a warning.
class NoneOrBoth {
  String? a;
  String? b;
}

/// Where what a member admits is not said exactly, not oneOf is ignored, with a warning.
typedef OneOfUnsaid = List<Object?>;

sealed class HasA { // oneOf, or null
  HasAObject1,
  HasAList(List<Object?>),
  HasAString(String),
  HasANum(num),
  HasABool(bool),
}

class HasAObject1 implements HasA {
  required Object? a;
}

/// not $ref leaves what the schema it reaches leaves.
class NotRef {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// With the keywords next to it, it leaves the objects without a or without b: ignored, with a warning.
class NotRefBeside {
  String? a;
  String? b;
}

/// A member's $ref is read as NotRef's: the objects with neither key.
class NotRefMember {
  Map<String, Object?> additionalProperties;
  absent 'a';
  absent 'b';
}
