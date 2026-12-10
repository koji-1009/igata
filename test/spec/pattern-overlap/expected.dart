/// An x-a key matches both patterns; other x- keys the wider one.
typedef NarrowAndWide = Map<String, num>;

typedef WideAndNarrowOthers = Map<String, Object?>;

/// Two patterns of the same keys give them both types.
typedef SameKeys = Map<String, num>;

/// A key both patterns match has both types, the others one: values that differ by key are `Map<String, Object?>`, with a note.
typedef SomeKeysOfBoth = Map<String, Object?>;

/// A pattern with alternatives applies to the keys any of them matches; other keys have any value.
typedef Alternatives = Map<String, Object?>;

class WithProperty {
  String? xId; // 'x-id'
  Map<String, Object?> additionalProperties;
}

/// Every key propertyNames admits matches the pattern: additionalProperties applies to none.
typedef NamesWithinPattern = Map<String, num>;

typedef NamesWithinPatternClosed = Map<String, num>;

typedef NamesSamePattern = Map<String, num>;
