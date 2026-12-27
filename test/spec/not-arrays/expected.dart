typedef Pairs = List<String>;

typedef PairsMax = List<String>;

/// Min items: `1`
typedef NotOne = List<Object?>;

typedef NotAnyArrays = List<Object?>;

/// A length in a member of not is read too: the longer arrays are a list, with no warning.
typedef NotShort = List<String>;

/// Min items: `2`
typedef TwoOrMore = List<Object?>;

sealed class FewOrText { // oneOf
  FewOrTextStringList(List<String>),
  FewOrTextString(String),
}

typedef OneAtMost = List<String>;
