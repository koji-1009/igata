/// Min items: `2`
class Point(String item1, num item2);

class IntPoint(String item1, int item2);

sealed class Scalar { // oneOf
  ScalarString(String),
  ScalarInt(int),
  ScalarBool(bool),
}

sealed class NoBool { // oneOf
  NoBoolString(String),
  NoBoolInt(int),
}

sealed class Names { // oneOf
  NamesString(String),
  NamesStringList(List<String>),
}

sealed class Letters { // oneOf
  LettersString(String),
  LettersList2ItemList(List<LettersList2Item>),
}

enum LettersList2Item {
  a('a'),
  b('b'),
}

sealed class Pair { // anyOf
  PairList1,
  PairList2,
}

/// Min items: `2`
class PairList1(String item1, int item2) implements Pair;

/// Min items: `3`
class PairList2(String item1, int item2, bool item3) implements Pair;

sealed class Short { // anyOf
  ShortList1,
  ShortList2,
}

/// Min items: `2`
/// Max items: `2`
class ShortList1(String item1, int item2) implements Short;

/// Min items: `2`
/// Max items: `2`
class ShortList2(ShortList2Item1 item1, int item2) implements Short;

enum ShortList2Item1 {
  b('b'),
}
