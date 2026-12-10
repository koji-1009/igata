/// Beside a value with a fraction, a number is int where it is written as an integer that int holds, double otherwise.
/// YAML-only forms become the number they mean.
enum Numbers {
  $1_5(1.5),
  $10000000000_0(10000000000.0),
  $100_0(100.0),
  $0(0),
  $12345678901234567000_0(12345678901234567000.0),
  $31(31),
  $15(15),
}

enum Strings { // or null
  $150('1.50'),
  yes('yes'),
  true$(true),
}

/// Keys keep their order, integer-like ones too.
class Ordered {
  String? $200; // '200'
  String? b;
  String? $0; // '0'
}

class Base {
  int? id;
}

class Copy {
  int? id;
}

enum Codes {
  a('a'),
  b('b'),
}

enum SameCodes {
  a('a'),
  b('b'),
}

enum Huge {
  $2(2),
}
