/// maxLength 0 admits only the empty string, which it lists.
enum Empty {
  $(''),
}

/// So a oneOf member with it lists it, beside the other member's values.
enum Effort {
  $(''),
  none('none'),
  low('low'),
}

/// minLength above maxLength admits no string.
typedef NoString = Never;

/// Other lengths are not a type.
///
/// Max length: `2`
typedef Short = String;

/// Lengths count characters, not UTF-16 units, and drop the enum values they reject.
enum Lengths {
  a('a'),
  $('😀'),
}

/// A string keyword leaves the other values alone.
enum Mixed {
  $1(1),
  x('x'),
}

/// pattern drops the values it does not match.
enum Pattern {
  ab('ab'),
}

/// Bounds drop the numbers outside them.
enum Range {
  $5(5),
}

/// Bounds compare numbers by value, exponents too, and leave other kinds alone.
enum Exponents {
  $500(500),
  false$(false),
}

/// multipleOf by decimal value, not floating point.
enum Multiples {
  $0_3(0.3),
  $0_5(0.5),
  $0_6(0.6),
}

/// multipleOf drops the others.
enum Even {
  $2(2),
  $4(4),
}

/// A const the keywords reject admits nothing.
typedef ConstOut = Never;

/// Bounds that admit one number list it.
enum Exact {
  $3(3),
}

/// A decimal one too.
enum Point {
  $2_5(2.5),
}

/// A negative one too.
enum Negative {
  minus2(-2),
}

/// The tighter of minimum and exclusiveMinimum bounds it.
enum InclusiveTighter {
  $3(3),
}

/// Either one.
enum ExclusiveTighter {
  $4(4),
}

/// A multipleOf that is not positive is not read.
enum Zero {
  $1(1),
  $2(2),
}

/// Fractional bounds with one integer between them list it.
enum OneInteger {
  $2(2),
}

/// Bounds with no integer between them admit no integer.
typedef NoInteger = Never;

/// minimum above maximum admits no number.
typedef NoNumber = Never;

/// Nor do exclusive bounds that meet.
typedef Open = Never;

/// Other ranges are not a type.
///
/// Minimum: `1`
/// Maximum: `100`
typedef Wide = num;

/// A pattern ECMA-262 cannot read drops nothing.
enum BadPattern {
  a('a'),
}

/// A multipleOf that is not positive is not read between bounds either.
///
/// Minimum: `1`
/// Maximum: `3`
typedef ZeroStep = int;
