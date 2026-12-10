/// additionalProperties in a member evaluates the keys the schema requires but does not declare.
class Strings {
  required String id;
  required String name;
  Map<String, String> additionalProperties;
}

/// A boolean member evaluates no item.
typedef First = List<String>;

/// Where the member's if admits the object, only id is evaluated, which two keys cannot be: else holds and evaluates extra, read for every value, since Dart has no type for the values if does not admit, with a warning.
class Unsaid {
  String? id;
  String? extra;
  closed;
}
