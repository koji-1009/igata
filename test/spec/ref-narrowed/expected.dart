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

class Short(String item1, int item2);
