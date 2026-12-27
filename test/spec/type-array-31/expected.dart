typedef Name = String?;

typedef Tags = List<String?>?;

class Point { // or null
  required num x;
  IgataOmittable<num?> y;
}

enum Choice { // or null
  a('a'),
  b('b'),
}

typedef NotNull = String;

/// An integer is a number: of both, num.
typedef IntOrNum = num;

/// 3.1 has no nullable keyword: it constrains nothing.
typedef Legacy = String;
