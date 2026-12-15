/// Keys a pattern matches have its type; with additionalProperties: false, no others.
class Closed {
  String? name;
  Map<String, String> additionalProperties;
}

/// Without additionalProperties, other keys have any value.
typedef Open = Map<String, Object?>;

class OpenWithProperties {
  String? name;
  Map<String, Object?> additionalProperties;
}

/// The other keys have additionalProperties' type: values that differ by key are `Map<String, Object?>`, with a note.
typedef Others = Map<String, Object?>;

/// A property a pattern matches has both types.
class Declared {
  DeclaredXId? xId; // 'x-id'
  Map<String, Object?> additionalProperties;
}

enum DeclaredXId {
  v('v'),
}

/// A pattern of fixed text names its keys: a class of them, closed to them.
class Finite {
  num? a;
  num? b;
  closed;
}

/// The write view leaves out the readOnly property: b is all that stays.
class FiniteLeftOut {
  num? a;
  num? b;
  closed;
}

/// The write view leaves out the readOnly property: b is all that stays.
class FiniteLeftOutInput {
  num? b;
  closed to 'a', 'b';
}

/// Patterns of different types are `Map<String, Object?>`, with a note.
typedef Unwritten = Map<String, Object?>;

/// propertyNames is ignored, with a warning: the map is keyed by any string.
typedef Names = Map<String, String>;

/// A property propertyNames does not admit is not there.
class NamesDeclared {
  String? xA; // 'x-a'
  absent 'b';
}

class NamesFinite {
  int? a;
  int? b;
  closed;
}

/// Values that differ by key are `Map<String, Object?>`, with a note.
typedef NamesAndPatterns = Map<String, Object?>;

/// A required key propertyNames does not admit admits nothing.
typedef NamesRequired = Never;

typedef NamesUnwritten = Map<String, Object?>;

// POST /finite
mutation postFinite: PostFiniteOperation -> PostFiniteResult {
  FiniteLeftOutInput? body; // application/json
  /// ok
  204 PostFiniteResult204;
  unexpected PostFiniteResultUnexpected;
  other PostFiniteResultOther;
  future PostFiniteResultFuture;
  dataOrThrow: void;
}
