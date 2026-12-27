/// additionalProperties in a member evaluates the keys the schema requires but does not declare.
class Strings {
  required String id;
  required String name;
  Map<String, String> additionalProperties;
}

/// So does its own unevaluatedProperties.
class OwnKeyword {
  required String a;
  Map<String, String> additionalProperties;
}

/// That of an anyOf member where the member matches.
class OwnInBranch {
  required String a;
  Map<String, String> additionalProperties;
}

/// A member's own unevaluatedItems evaluates every item.
typedef OwnItems = List<String>;

/// A boolean member evaluates no item.
typedef First = List<String>;

/// Nor a key.
class NoKey {
  String? a;
  String? b;
  closed;
}

/// required evaluates no key, so none of these is admitted.
typedef RequiredAlone = Never;

/// Nor does dependentRequired.
class DependentKeys {
  String? a;
  String? d;
  closed;
}

/// contains in a member evaluates the items it matches where that member matches: all strings, or a number at most.
sealed class Contained { // oneOf
  ContainedStringList(List<String>),
  ContainedNumList(List<num>),
}

/// contains evaluates no item where maxContains is 0.
typedef NoneContained = List<num>;

/// Where the member's if admits the object, only id is evaluated, which two keys cannot be: else holds and evaluates extra, read for every value, since Dart has no type for the values if does not admit, with a warning.
class Unsaid {
  String? id;
  String? extra;
  closed;
}
