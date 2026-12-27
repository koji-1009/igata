/// integer admits only whole numbers.
enum Whole {
  $1(1),
  $2(2),
}

enum Any {
  $1(1),
  $1_5(1.5),
}

enum Mixed {
  $1(1),
  a('a'),
}

/// Where no value has a fraction, numbers written with a zero fraction are int.
enum Score {
  $1(1),
  $2(2),
}
