/// number does not admit false by its kind, so false, which two members list, is left out.
sealed class FalseTwice { // oneOf
  FalseTwiceNum(num),
  FalseTwiceString,
  FalseTwiceString2,
}

enum FalseTwiceString implements FalseTwice {
  none('none'),
}

enum FalseTwiceString2 implements FalseTwice {
  off('off'),
}

/// Nor true.
sealed class TrueTwice { // oneOf
  TrueTwiceNum(num),
  TrueTwiceString,
  TrueTwiceString2,
}

enum TrueTwiceString implements TrueTwice {
  all('all'),
}

enum TrueTwiceString2 implements TrueTwice {
  any('any'),
}

/// boolean does not admit a number by its kind.
sealed class ZeroTwice { // oneOf
  ZeroTwiceBool(bool),
  ZeroTwiceString,
  ZeroTwiceString2,
}

enum ZeroTwiceString implements ZeroTwice {
  no('no'),
}

enum ZeroTwiceString2 implements ZeroTwice {
  zero('zero'),
}

/// Nor does string.
sealed class OneTwice { // oneOf
  OneTwiceString(String),
  OneTwiceInt,
}

enum OneTwiceInt implements OneTwice {
  $2(2),
}

/// boolean is true or false: true, which every member admits, is in none, and false in boolean alone.
enum OnTwice {
  false$(false),
  all('all'),
  any('any'),
}

/// So not leaves false of boolean.
enum Off {
  false$(false),
}

/// integer admits 0 by its kind: Dart has no type for the integers but 0, so not is ignored, with a warning.
typedef NonZero = int;
