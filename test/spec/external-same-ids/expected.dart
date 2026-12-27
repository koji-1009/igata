/// bundle.yaml has a schema of the $id sizes.yaml, whose size is a string.
class Order {
  Size? size;
  Size? width;
}

typedef Size = String;

/// The size of the file sizes.yaml, read after it, is a number.
class Paper {
  Size2? size;
  Size2? width;
}

typedef Size2 = num;

/// A $dynamicRef reaches the $dynamicAnchor of a file with an $id of its own.
class Tree {
  TreeNext? next;
}

class TreeNext {
  Tree? to;
}
