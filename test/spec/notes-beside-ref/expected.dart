typedef Tuple = List<Object?>;

/// Items that differ by position are noted where the keywords beside a $ref say them.
typedef Pair = List<Object?>;

typedef Coordinates = List<Object?>;

/// Not where the $ref's schema does.
typedef Located = Coordinates;

/// Min items: `1`
typedef Bounded = Coordinates;

sealed class Row { // oneOf
  RowList(List<Object?>),
  RowString(String),
}

/// Its other items are integers, which its type does not say.
sealed class RowToo { // oneOf
  RowTooList(List<Object?>),
  RowTooString(String),
}
