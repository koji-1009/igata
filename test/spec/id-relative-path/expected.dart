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
