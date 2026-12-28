typedef Pair = List<Object?>;

typedef ItemsBranchRef = List<Object?>;

typedef ItemsBranchAllOf = List<Object?>;

typedef ItemsBranchIf = List<Object?>;

typedef ItemsBranchNone = List<String>;

typedef ItemsBranchElse = List<Object?>;

typedef ItemsNested = List<Object?>;

typedef Tuple = List<Object?>;

typedef ItemsDiamond = List<String>;

typedef TupleClosed = List<String>;

typedef MemberClosed = List<String>;

typedef MemberAny = List<String>;

sealed class AnyOfTuples { // anyOf
  AnyOfTuplesStringList(List<String>),
  AnyOfTuplesIntList(List<int>),
}

class ElseFalseItems(String item1);
