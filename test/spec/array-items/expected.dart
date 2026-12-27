typedef Tags = List<String>;

typedef Matrix = List<List<num>>;

/// items without type asks only of arrays: the other kinds pass it.
sealed class Untyped { // oneOf, or null
  UntypedMap(Map<String, Object?>),
  UntypedBoolList(List<bool>),
  UntypedString(String),
  UntypedNum(num),
  UntypedBool(bool),
}

typedef NoItems = List<Object?>;

typedef Anything = Object?;

class Bag {
  List<Anything>? values;
}
