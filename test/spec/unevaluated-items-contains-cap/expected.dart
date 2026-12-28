/// The member with contains matches or not, beside each of 498 others: 998 cases, which are read.
typedef Plain = List<String>;

/// Any set of the 17 members can match together: 131,072 cases, more than the 1000 read, so unevaluatedItems is not typed, with a note.
typedef Many = List<Object?>;

/// So can any set of the members of two anyOfs, five of each: 1024 cases, with the note.
typedef Pairs = List<Object?>;

/// The note is there also where the array is an else: ten members make 1024 cases.
sealed class NameOrMany { // oneOf
  NameOrManyString(String),
  NameOrManyList(List<Object?>),
}

/// Five and four make 512, which are read: every item matches one of the contains, a string. More than six of them say more than the kind, so which are met is not told, and each is warned of.
typedef PairsRead = List<String>;

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

/// Every array has a string or an integer, so a member matches; with 31 items by position that is not told, and both contains are warned of.
///
/// Min items: `1`
typedef Wide = List<StringOrInt>;

/// So with 16, each a string or an integer: 65,536 arrays, more than the 20,000 read.
///
/// Min items: `1`
typedef ManyPrefixes = List<StringOrInt>;

/// And with 14: 16,384 arrays, times the lengths past them.
///
/// Min items: `1`
typedef ManyLengths = List<StringOrInt>;
