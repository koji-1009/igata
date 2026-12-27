/// A key no pattern matches has additionalProperties' value: values that differ by key are `Map<String, Object?>`, with a note.
typedef Fallback = Map<String, Object?>;

/// Without patternProperties, a closed object admits no key, whatever propertyNames admits.
typedef Closed = Map<String, Never>;

/// A closed object's keys are those patternProperties gives a value: a map of its type.
typedef ClosedExtensions = Map<String, String>;
