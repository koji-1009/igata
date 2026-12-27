typedef Pair = List<Object?>;

typedef ItemsBranchRef = List<Object?>;

typedef ItemsBranchAllOf = List<Object?>;

typedef ItemsBranchIf = List<Object?>;

typedef ItemsBranchNone = List<String>;

typedef ItemsNested = List<Object?>;

typedef Tuple = List<Object?>;

sealed class ItemsDiamond { // anyOf
  ItemsDiamondStringList(List<String>),
  ItemsDiamondList2,
}

/// Min items: `1`
class ItemsDiamondList2(String item1) implements ItemsDiamond;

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
