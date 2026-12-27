enum Coin {
  a('a'),
  $1(1),
}

/// Of no object, unevaluatedProperties says nothing.
typedef CoinToo = Coin;

sealed class Base { // oneOf
  BaseString,
  BaseObject2,
  BaseInt(int),
}

enum BaseString implements Base, Part {
  a('a'),
  b('b'),
}

class BaseObject2 implements Base, Part {
  String? z;
}

/// The type leaves the first two members as they are.
sealed class Part { // oneOf
  BaseString,
  BaseObject2,
}
