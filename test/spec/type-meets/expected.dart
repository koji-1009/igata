/// type next to enum: the values both allow.
enum TypedEnum {
  a('a'),
}

/// type: [string, null] with type: string is String.
typedef NullableNarrowed = String;

/// Two enums allow the values in both.
enum EnumsMeet {
  b('b'),
}

/// No value is both: Never.
typedef Contradiction = Never;

/// Object keywords constrain only objects, so the strings type names pass them.
typedef NotAnObject = String;

/// So do array keywords.
typedef NotAnArray = String;
