class Tree {
  List<Any>? kids;
}

typedef Any = Object?;

typedef Inner = Object?;

typedef Outer = List<Inner>;

typedef Outer2 = List<Inner2>;

typedef Inner2 = Object?;

class Branch {
  List<Branch>? kids;
}

sealed class Chain { // anyOf
  ChainList(List<Chain>),
}

sealed class Pair { // anyOf
  PairVariant1((String, Pair)),
}

sealed class Knot { // anyOf
  KnotStrands(Strands),
}

typedef Strands = List<Knot>;

sealed class Strand { // anyOf
  StrandRope(Rope),
}

typedef Rope = List<Strand>;

sealed class Ring { // anyOf
  RingString(String),
  RingLink(Link),
}

typedef Link = List<Ring>;
