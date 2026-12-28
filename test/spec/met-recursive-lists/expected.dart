sealed class Rows { // oneOf
  RowsList(List<Rows>),
  RowsString(String),
}

sealed class Cells { // oneOf
  CellsList(List<Cells>),
  CellsInt(int),
}

class BothItem(List<BothItem>);

/// An item of both is both again: a list of itself.
typedef Both = List<BothItem>;

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

/// No value is an item of X and Y past the first position, whose second would be a string and an integer.
typedef First = List<StringOrInt>;

/// Nor of Second, though it is reached while the items of First are met: its one item is a string.
typedef Second = List<String>;

/// Min items: `2`
typedef U = List<Object?>;

typedef X = List<Object?>;

/// Min items: `2`
typedef V = List<Object?>;

typedef Y = List<Object?>;
