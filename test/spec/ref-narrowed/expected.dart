/// Min items: `2`
typedef Point = (String, num);

typedef IntPoint = (String, int);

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
  PairVariant1((String, int)),
  PairVariant2((String, int, bool)),
}

sealed class Short { // anyOf
  ShortVariant1((String, int)),
  ShortVariant2((ShortList2Item1, int)),
}

enum ShortList2Item1 {
  b('b'),
}
