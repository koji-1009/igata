/// true is of two members, so of a member of other kinds too, false is left.
sealed class OneBoolean { // oneOf
  OneBooleanString(String),
  OneBooleanBool,
}

enum OneBooleanBool implements OneBoolean {
  false$(false),
}

sealed class Flag { // oneOf
  FlagString(String),
  FlagBool(bool),
}

/// So it is of a reference's.
sealed class ReferredBoolean { // oneOf
  ReferredBooleanString(String),
  ReferredBooleanBool,
}

enum ReferredBooleanBool implements ReferredBoolean {
  false$(false),
}

/// The second admits every string and integer too: no string is left, and the numbers stay, as no Dart type says those but the integers.
///
/// Min items: `2`
sealed class Integers { // oneOf, or null
  IntegersMap(Map<String, Object?>),
  IntegersList(List<Object?>),
  IntegersNum(num),
  IntegersBool(bool),
}

/// additionalProperties: true asks nothing, so the second admits every object, and those with an id are of two.
class OpenObjects {
  Map<String, Object?> additionalProperties;
  absent 'id';
}

/// Nor does items: {}.
typedef OpenLists = List<Never>;
