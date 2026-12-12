/// Min items: `2`
class Tuple(String item1, int item2);

/// Min items: `2`
class Tuple2(String item1, int item2);

typedef TupleBoth = Tuple;

sealed class Mixed { // oneOf
  MixedString,
  MixedInt(int),
}

enum MixedString implements Mixed {
  a('a'),
  b('b'),
}

sealed class Mixed2 { // oneOf
  Mixed2String,
  Mixed2Int(int),
}

enum Mixed2String implements Mixed2 {
  a('a'),
  b('b'),
}

typedef MixedBoth = Mixed;

enum Odd {
  aB('a b'),
  aB2('a_b'),
}

enum Wide {
  aB('a_b'),
  aB2('a b'),
  c('c'),
}

typedef OddBoth = Odd;

enum OddBytes {
  aB('a_b'),
  aB2('a b'),
}
