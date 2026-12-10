/// The member with contains matches or not, beside each of 498 others: 998 cases, which are read.
typedef Plain = List<String>;

/// Any set of the 17 members can match together: 131,072 cases, more than the 1000 read, so unevaluatedItems is not typed, with a note.
typedef Many = List<Object?>;

/// Min items: `1`
typedef Wide = List<String>;

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

/// Min items: `1`
typedef ManyPrefixes = List<StringOrInt>;

/// Min items: `1`
typedef ManyLengths = List<StringOrInt>;
