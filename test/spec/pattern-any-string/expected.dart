/// A pattern every string matches is String.
///
/// Pattern: `[\s\S]*`
typedef AnyText = String;

/// Pattern: `^a$|^[^]*$`
typedef AnyTextOrA = String;

/// Every key matches the pattern: a map of its type.
typedef Keys = Map<String, String>;

/// additionalProperties applies to no key.
typedef KeysClosed = Map<String, String>;

typedef KeysOthers = Map<String, String>;

/// An x- key has both patterns' types.
typedef KeysAndTemplate = Map<String, String>;

class KeysAndProperty {
  String? id;
  required String k;
  Map<String, String> additionalProperties;
}

/// propertyNames that admits every key keys the object by any string.
typedef Names = Map<String, String>;

typedef NamesAndKeys = Map<String, num>;
