class Line implements LineOrText, LineOrNumber {
  required String id;
}

typedef Counts = Map<String, int>;

sealed class LineOrText { // oneOf
  Line,
  LineOrTextString(String),
}

sealed class CountsOrText { // oneOf
  CountsOrTextCounts(Counts),
  CountsOrTextString(String),
}

typedef LineLeft = Line;

typedef CountsLeft = Counts;

sealed class LineOrNumber { // oneOf
  Line,
  LineOrNumberNum(num),
}

typedef LineOfBoth = Line;

/// Min properties: `1`
typedef LineOfMore = Line;
