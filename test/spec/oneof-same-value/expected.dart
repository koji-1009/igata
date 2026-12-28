/// oneOf compares numbers by value: 1 and 1.0 are one value two members admit, so neither does.
enum SameNumber {
  x('x'),
}

/// So are 100 and 1e2.
enum SameInEnums {
  $2(2),
  $3(3),
}
