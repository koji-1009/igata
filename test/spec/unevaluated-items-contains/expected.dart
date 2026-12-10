/// contains evaluates the items it matches, and no other item is admitted: every item is a string, and there is one at least.
typedef Matched = List<String>;

/// Every item matches contains, so minContains and maxContains bound the length.
typedef Bounded = List<String>;

/// minContains 0 admits no item too.
typedef Optional = List<String>;

/// More items than maxContains admits are required.
typedef Impossible = Never;

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// An item contains does not match is of the type unevaluatedItems says; which item is a string a list does not say: contains is ignored, with a warning.
typedef Typed = List<StringOrNum>;

/// Items past prefixItems are those contains matches, and a number never does: strings follow it, so `List<Object?>`, with a note.
typedef Prefixed = List<Object?>;

/// contains: {} evaluates every item.
typedef Everything = List<Object?>;

/// maxContains 0: no item matches contains, so it evaluates none.
typedef NoneMatch = List<Never>;

/// maxContains 0: the items are of the type unevaluatedItems says; the strings contains does not match a list does not say: ignored, with a warning.
typedef NoneMatchUnsaid = List<String>;

/// Where it would match only items of another type, maxContains 0 asks nothing of the strings: no item is 1, with no warning.
typedef NoneMatchApart = List<String>;

/// A member's contains with maxContains 0 evaluates none: the other contains alone evaluates the items, which it says.
typedef NoneMatchBeside = List<String>;

/// Without type, the items contains evaluates are an array of them.
sealed class Untyped { // oneOf, or null
  UntypedMap(Map<String, Object?>),
  UntypedStringList(List<String>),
  UntypedString(String),
  UntypedNum(num),
  UntypedBool(bool),
}

/// contains in an allOf member evaluates the items it matches.
typedef InAllOf = List<String>;

typedef HasString = List<Object?>;

/// contains in a $ref target evaluates the items it matches.
typedef ViaRef = List<String>;

/// An item matches one contains or the other, which a list does not say: both are ignored, with a warning.
typedef TwoSources = List<StringOrNum>;

/// An anyOf member's contains evaluates the items it matches where the member matches, and both may.
typedef Either = List<StringOrNum>;

/// else evaluates where if does not admit the value: the items left depend on it, so unevaluatedItems is ignored, with a warning.
typedef Undecided = List<Object?>;

typedef ClosedPair = List<Object?>;

typedef TaggedPair = ClosedPair;
