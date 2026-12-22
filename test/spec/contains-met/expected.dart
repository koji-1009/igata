/// The first item matches and the second does not: both keywords are met.
///
/// Min items: `2`
class Both(String item1, int item2);

/// Each of the two items matches.
///
/// Min items: `2`
class Either(String item1, String item2);

/// The first item is there and matches, and no other does.
///
/// Min items: `1`
typedef OfPrefix = List<Object?>;

/// The first item may be left out, as none need match.
typedef NoneNeeded = List<Object?>;

/// Every item is of the schema contains gives.
///
/// Min items: `1`
typedef Alike = List<String>;

/// No more than maxItems match, but none may.
///
/// Min items: `1`
/// Max items: `3`
typedef OfLength = List<String>;

/// The empty array alone does not meet it: a length, which is no warning.
typedef NotEmpty = List<Object?>;

/// No item matches false: no array is admitted, which the type does not say.
typedef NoneMatches = List<int>;

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

/// None may match, and more than two.
typedef Unmet = List<StringOrInt>;
