/// Array keywords without type ask only of arrays: the other kinds pass them.
sealed class Items { // oneOf, or null
  ItemsMap(Map<String, Object?>),
  ItemsStringList(List<String>),
  ItemsString(String),
  ItemsNum(num),
  ItemsBool(bool),
}

/// A reference to such a schema stays, and the items it reads are its own.
///
/// Max items: `1`
typedef Short = Items?;

typedef Tags = List<String>;

/// Annotations only.
typedef Documented = Object?;

/// An array reference beside a schema that admits any value stays.
typedef Labeled = Tags;

/// An array whose items meet a reference to it and add nothing to its type are it: a class that holds its value.
class Tree(List<Tree>);

class Named { // or null
  String? a;
}

/// maxItems beside a reference to a schema that names no arrays adds nothing: the reference stays.
typedef OneNamed = Named?;

typedef TagsOrNull = List<String>?;

/// A $ref to a schema that admits arrays among other kinds stays where maxItems meets it: the other kinds its type names pass the array keywords.
///
/// Max items: `1`
typedef OneOrNull = TagsOrNull;

/// Where the other member admits arrays only, its arrays alone are left, a list of their own: its other kinds meet none of it.
///
/// Max items: `1`
typedef OneArray = List<String>;

/// Where nothing it meets admits arrays only, the reference stays, null with it.
///
/// Max items: `1`
typedef OneOrNullStill = TagsOrNull;

/// An array among other kinds meets a $ref to an array too.
///
/// Max items: `1`
typedef TagsBesideNullable = Tags;

/// Two such references meet item by item: arrays of no item, or null.
typedef BothOrNull = List<Never>?;

typedef NotNullTags = List<String>;

/// Its keywords are read together: not leaves arrays only.
///
/// Max items: `1`
typedef OneNotNull = NotNullTags;

sealed class TagsOrEmpty { // anyOf
  TagsOrEmptyTags(Tags),
  TagsOrEmptyString,
}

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

typedef CountsOrNull = List<int>?;
