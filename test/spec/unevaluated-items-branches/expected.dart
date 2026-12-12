typedef Pair = List<Object?>;

typedef ItemsBranchRef = List<Object?>;

typedef ItemsBranchAllOf = List<Object?>;

typedef ItemsBranchIf = List<Object?>;

typedef ItemsBranchNone = List<String>;

typedef ItemsNested = List<Object?>;

typedef Tuple = List<Object?>;

typedef ItemsDiamond = List<String>;

typedef TupleClosed = List<String>;

typedef MemberClosed = List<String>;

typedef Spread = List<Object?>;

sealed class SpreadTyped { // anyOf
  SpreadTypedList(List<Object?>),
  SpreadTypedString(String),
}

sealed class AnyOfTuples { // anyOf
  AnyOfTuplesStringList(List<String>),
  AnyOfTuplesIntList(List<int>),
}

class ElseFalseItems(String item1);

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

typedef AnyOfContains = List<StringOrInt>;
