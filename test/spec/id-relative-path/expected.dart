class Leaf {
  String? x;
}

/// Reached by its $id, the inner schema's $id is resolved once: its $ref reaches schemas/leaf.
class Holder {
  HolderInner? inner;
}

class HolderInner {
  Leaf? leaf;
}

/// So is one a pointer leads into, and that of a schema on the way, against it.
class Order {
  Lines? lines;
  Parts? parts;
}

typedef Lines = List<Leaf>;

typedef Parts = List<Leaf>;
