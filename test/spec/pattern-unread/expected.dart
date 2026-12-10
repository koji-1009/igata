/// Which keys a lookahead matches is not read: values that may differ by key are `Map<String, Object?>`, with a note.
typedef Others = Map<String, Object?>;

/// Values of one type are of it, whichever keys the pattern matches.
typedef SameType = Map<String, String>;

/// Nor is it read where every key propertyNames admits matches it: `Map<String, Object?>`, with a note.
typedef NamesWithin = Map<String, Object?>;
