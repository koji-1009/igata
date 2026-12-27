/// An integer is a number with no fraction, by its exact value: 1e400 is one, which no Dart int holds, so it is left out, with a warning.
enum Huge {
  $2(2),
}

/// So is an integer past the 64-bit int, which a double holds.
enum PastInt64 {
  $2(2),
}

/// 1e-400 is not, though a double rounds it to 0.
enum Tiny {
  $2(2),
}

/// Values meet by their exact value, whatever their notation: 1.25 is 1.250, 100 is 1e2.
enum Decimals {
  $1_25(1.25),
  $100(100),
}

/// Integers past those a double holds exactly keep their value.
enum Unsafe {
  $9007199254740993(9007199254740993),
  $9007199254740994(9007199254740994),
}

/// -0 is the integer 0.
enum NegativeZero {
  $0(0),
  $1(1),
}

/// A count that is not an integer is ignored.
typedef TinyMax = List<Object?>;

/// So is maxProperties.
typedef TinyMaxProperties = Map<String, Object?>;

enum NegativeHuge {
  $2(2),
}

enum FarExponents {
  $2(2),
}

enum Nested {
  $2(2),
}

typedef NotHuge = int;

enum NotNotHuge {
  $2(2),
}

/// Max items: `0.0`
typedef ZeroMax = List<Never>;

/// One that else lists is left out too, with a warning.
enum HugeOrNull { // or null
  $2(2),
}
