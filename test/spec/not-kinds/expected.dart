/// not of a schema that admits everything admits nothing.
typedef NotAnything = Never;

/// not false admits everything.
typedef NotFalse = String;

/// not true admits nothing.
typedef NotTrue = Never;

/// not type leaves the other kinds.
typedef NotNull = String;

/// Or the kinds a type list does not name.
sealed class NotTypes { // oneOf
  NotTypesList(List<Object?>),
  NotTypesNum(num),
  NotTypesBool(bool),
}

/// not $ref leaves what the schema it reaches leaves.
sealed class NotRef { // oneOf, or null
  NotRefMap(Map<String, Object?>),
  NotRefList(List<Object?>),
  NotRefNum(num),
  NotRefBool(bool),
}

/// But Dart has no type for the numbers that are not integers: ignored, with a warning.
typedef NotInteger = num;

/// So is a not with a length.
typedef NotEmpty = String;

/// not required is the objects without the key.
class NotRequired {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// not enum leaves out the values it lists.
enum NotListed {
  a('a'),
  c('c'),
}

/// An object is no string not could leave out.
typedef OtherKind = Map<String, Object?>;
