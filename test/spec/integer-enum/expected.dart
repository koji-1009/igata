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

typedef Count = int;

typedef IntOrNum = num;
