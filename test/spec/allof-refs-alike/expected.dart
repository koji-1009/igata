/// Min items: `2`
typedef Tuple = (String, int);

/// Min items: `2`
typedef Tuple2 = (String, int);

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
