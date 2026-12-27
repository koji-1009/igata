sealed class Counted { // anyOf
  CountedStringList(List<String>),
  CountedString(String),
}

/// maxItems beside a reference makes the arrays of a member one item, which its contains says: ["a"], or a string.
///
/// Max items: `1`
sealed class OneCounted { // anyOf
  OneCountedList1ItemList(List<OneCountedList1Item>),
  OneCountedString(String),
}

enum OneCountedList1Item {
  a('a'),
}

/// Any value.
typedef Base = Object?;

typedef Retyped = List<String>;

enum OneRetypedItem {
  a('a'),
}

/// So where the array is beside a $ref itself.
///
/// Max items: `1`
typedef OneRetyped = List<OneRetypedItem>;

typedef RetypedOrNull = Retyped?;

enum OneRetypedOrNullItem {
  a('a'),
}

/// And where that is a member of a union.
///
/// Max items: `1`
typedef OneRetypedOrNull = List<OneRetypedOrNullItem>?;
