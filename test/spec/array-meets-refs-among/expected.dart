typedef TagsOrNull = List<String>?;

/// A $ref to a schema that admits arrays among other kinds stays where maxItems meets it: the other kinds its type names pass the array keywords.
///
/// Max items: `1`
typedef OneOrNull = TagsOrNull;

/// Where the other member admits arrays only, its arrays alone are left, a list of their own: its other kinds meet none of it.
///
/// Max items: `1`
typedef OneArray = List<String>;

typedef NotNullTags = List<String>;

/// Its keywords are read together: not leaves arrays only.
///
/// Max items: `1`
typedef OneNotNull = NotNullTags;

sealed class TagsOrEmpty { // anyOf
  TagsOrEmptyTags(Tags),
  TagsOrEmptyString,
}

typedef Tags = List<String>;

enum TagsOrEmptyString implements TagsOrEmpty {
  $(''),
}

/// Its arrays are those of its members, through a $ref too.
///
/// Max items: `1`
typedef OneOrEmpty = TagsOrEmpty;

enum Mixed {
  value1(<Object?>['a']),
  none('none'),
}

/// And its array values.
typedef OneMixed = Mixed;

/// But maxItems makes the arrays of a member one item, which its contains says: ["a"], or a string.
///
/// Max items: `1`
sealed class OneCounted { // anyOf
  OneCountedList1ItemList(List<OneCountedList1Item>),
  OneCountedString(String),
}

enum OneCountedList1Item {
  a('a'),
}

/// An array among other kinds meets a $ref to an array too.
///
/// Max items: `1`
typedef TagsBesideNullable = Tags;

/// Where nothing it meets admits arrays only, the reference stays, null with it.
///
/// Max items: `1`
typedef OneOrNullStill = TagsOrNull;

/// Two such references meet item by item: arrays of no item, or null.
typedef BothOrNull = List<Never>?;

typedef Later = List<String>;

typedef CountsOrNull = List<int>?;

sealed class Counted { // anyOf
  CountedStringList(List<String>),
  CountedString(String),
}
