/// A tree whose children are in another resource, reached through $ref.
class Tree {
  Omittable<Object?> data;
  List<Tree>? children;
}

/// The items reach the node anchor of the outermost resource they are reached through: from the document, the tree's.
typedef Children = List<Tree>;

/// Reached through this resource, the nodes the other resource reaches are strict trees.
class StrictTree {
  Omittable<Object?> data;
  List<StrictTree>? children;
  closed;
}

/// A $dynamicRef in a list of schemas, as its first item: items of any value follow, so the list is `List<Object?>`.
class Forest {
  Omittable<Object?> data;
  List<Object?>? first;
}

/// Reached through this resource, it reaches this one's node there too, in the same `List<Object?>`.
class StrictForest {
  Omittable<Object?> data;
  List<Object?>? first;
  closed;
}

/// A $ref to a $dynamicAnchor reaches it as an $anchor does, wherever the schema is used.
class Linked {
  Omittable<Object?> data;
  Linked? next;
}

/// So reached through this resource, the next node is still Linked; a $dynamicRef in its examples is data.
class StrictLinked {
  Omittable<Object?> data;
  Linked? next;
  closed;
}
