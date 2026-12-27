class Line {
  required String id;
}

typedef Counts = Map<String, int>;

class Point {
  required num x;
  closed;
}

sealed class Either { // oneOf
  EitherCounts(Counts),
  EitherString(String),
}

typedef BesideRef = Line;

typedef InAllOf = Counts;

typedef OfUnion = Either;

typedef OfClosed = Point;

class Named {
  String? a;
  String? b;
  closed;
}

typedef OfNamed = Named;

enum Listed {
  value1(<String, Object?>{'a': 1}),
  value2(<String, Object?>{'b': 2}),
}

typedef OfListed = Listed;

typedef Anything = Object?;

typedef OfAnything = Anything;
