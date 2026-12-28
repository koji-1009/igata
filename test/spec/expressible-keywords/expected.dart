/// Without applicators, unevaluatedProperties is additionalProperties.
typedef Unevaluated = Never;

/// So it closes an object.
typedef UnevaluatedEmpty = Map<String, Never>;

/// And types the other keys.
typedef UnevaluatedSchema = Map<String, String>;

/// unevaluatedItems is items.
typedef UnevaluatedItems = List<String>;

/// not of a schema that admits everything admits nothing.
typedef NotAnything = Never;

/// not false admits everything.
typedef NotNothing = String;

/// not true admits nothing.
typedef NotTrue = Never;

/// A not with a length is ignored, with a warning.
typedef NotTwo = String;

/// not type leaves the other kinds.
typedef NotNull = String;

/// Or the kinds a type list does not name.
sealed class NotTypes { // oneOf
  NotTypesList(List<Object?>),
  NotTypesNum(num),
  NotTypesBool(bool),
}

/// But Dart has no type for the numbers that are not integers: ignored, with a warning.
typedef NotInteger = num;

/// not required is the objects without one of the keys.
class NotRequired {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// not enum leaves out the values it lists.
enum NotEnum {
  a('a'),
  c('c'),
}

/// not $ref leaves what the schema it reaches leaves.
sealed class NotRef { // oneOf, or null
  NotRefMap(Map<String, Object?>),
  NotRefList(List<Object?>),
  NotRefNum(num),
  NotRefBool(bool),
}

/// An object is no string not could leave out.
typedef NotString = Map<String, Object?>;

/// But an object type admits an object not lists.
typedef NotObject = Map<String, Object?>;

/// And an array type an array.
typedef NotTuple = List<Object?>;

/// propertyNames false admits no key.
typedef NoNames = Map<String, Never>;

/// propertyNames const or enum lists the keys.
class OneName {
  String? a;
  int? c;
  closed;
}

/// A required key it does not list admits nothing.
typedef RequiredName = Never;

/// A pattern of keys is ignored, with a warning.
typedef PatternNames = Map<String, Object?>;

/// Names not leaves out are no keys.
typedef MixedNames = Map<String, Never>;

/// dependentRequired is a class without a, and one with b.
sealed class DepReq { // anyOf
  DepReqObject1,
  DepReqObject2,
}

class DepReqObject1 implements DepReq {
  String? b;
  absent 'a';
}

class DepReqObject2 implements DepReq {
  String? a;
  required String b;
}

/// dependentRequired with no keys asks nothing.
typedef NoDeps = Map<String, Object?>;

/// Object keywords like these do not apply to null.
sealed class OrNull { // anyOf, or null
  OrNullObject1,
  OrNullObject2,
}

class OrNullObject1 implements OrNull {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class OrNullObject2 implements OrNull {
  required Object? b;
}
