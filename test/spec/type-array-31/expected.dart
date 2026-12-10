typedef Name = String?;

typedef Tags = List<String?>?;

class Point { // or null
  required num x;
  Omittable<num?> y;
}

enum Choice { // or null
  a('a'),
  b('b'),
}

typedef NotNull = String;

/// 3.1 has no nullable keyword: it constrains nothing.
typedef Legacy = String;
