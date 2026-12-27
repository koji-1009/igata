/// The $id that a later reference leads to, not the file of its name.
class First {
  Later? size;
}

typedef Later = int;

/// The $id that only another file leads to, one read later.
class Wide {
  int? width;
  Box? box;
}

typedef Box = List<int>;

/// No string, which another file of one $id says.
typedef Kept = int;
