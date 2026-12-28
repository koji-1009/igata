sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// Both members may match, and the first bounds its strings: ["a", "b"] matches neither, which no type says.
typedef Bounded = List<StringOrNum>;

/// contains in members of two applicators: the oneOf's {} admits every array, so no item is a number, and the anyOf's contains evaluates the strings: every item is one, with one at least, a length: no warning.
typedef Apart = List<String>;

/// contains in a member of a member: a string makes it match and a number the other member, so only the empty array is left out, which is a length: no warning.
typedef Nested = List<StringOrNum>;

/// contains in then, which applies where if admits the value, and in an anyOf member: [1, 2] has the two items if asks for and not the string then asks for, which no type says.
typedef Conditional = List<StringOrNum>;

/// The prefix item is evaluated without the member, so the items past it are strings, one at least: positions and a length, which the note covers, with no warning.
typedef BesidePrefix = List<Object?>;

/// The one member's contains alone evaluates every item where it matches, which it must: two strings at least.
typedef OnlyMember = List<String>;

/// [1] matches the first member's type but not its contains, and no member matches, which no type says; where the second does not match, the first evaluates the same, so the second's contains asks nothing more; the items differ by position, so `List<Object?>`, with a note.
typedef PrefixedMember = List<Object?>;

/// contains of the schema and of a member: which items match each no type says.
typedef BesideOwn = List<StringOrNum>;

/// Members that evaluate no item, of another applicator, change nothing: where one member's contains matches, it evaluates every item, and where both do, the items are of either.
typedef BesideSizes = List<StringOrNum>;

/// A member of another applicator that evaluates the first item: where it matches, no contains alone evaluates every item, which no type says.
typedef PrefixInOther = List<Object?>;

/// Where the other member evaluates every item, the contains evaluates nothing more: it is typed.
sealed class OrAll { // anyOf
  OrAllStringList(List<String>),
  OrAllNumList(List<num>),
}

/// A member's items evaluates every item beside its contains: an array without a number is all strings, which the other member evaluates, so only the empty array is left out: no warning.
typedef OrBoth = List<StringOrNum>;

/// Past the prefix the other member evaluates, its contains is not counted: the first is typed; the other asks for two numbers, which no type says of the items past the first.
typedef PrefixTwo = List<StringOrNum>;

/// A member that asks for two matching items: ["a", 1] matches the other member alone, which leaves "a" unevaluated, but no type says so.
typedef TwoStrings = List<StringOrNum>;
