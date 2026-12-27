enum EmptyOrNull { // or null
  $(''),
}

enum Order {
  asc('asc'),
  desc('desc'),
}

enum Version {
  v1('v1'),
  v2('v2'),
}

enum Joint {
  input('input'),
  inlet('inlet'),
  output('output'),
  outlet('outlet'),
}

enum Short {
  a('a'),
  bb('bb'),
}

typedef TooLong = Never;

/// Pattern: `asc|desc`
typedef Unanchored = String;

/// Pattern: `^[ab]$`
typedef Several = String;

/// Pattern: `^(?!b)(a|b)$`
typedef Lookahead = String;

/// Pattern: `^(a|b)$`
typedef Untyped = Object?;

enum Tens {
  $10(10),
}

class Card {
  String get kind => 'card';
  CardSort? sort;
  CardCount? count;
}

enum CardSort {
  asc('asc'),
  desc('desc'),
}

enum CardCount {
  $1(1),
}
