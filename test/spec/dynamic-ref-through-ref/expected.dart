/// A tree whose children are in another resource, reached through $ref.
class Tree {
  IgataOmittable<Object?> data;
  List<Tree>? children;
}

/// The items reach the node anchor of the outermost resource they are reached through: from the document, the tree's.
typedef Children = List<Tree>;

/// Reached through this resource, the nodes the other resource reaches are strict trees.
class StrictTree {
  IgataOmittable<Object?> data;
  List<StrictTree>? children;
  closed;
}

/// A $dynamicRef in a list of schemas, as its first item: items of any value follow, so the list is `List<Object?>`.
class Forest {
  IgataOmittable<Object?> data;
  List<Object?>? first;
}

/// Reached through this resource, it reaches this one's node there too, in the same `List<Object?>`.
class StrictForest {
  IgataOmittable<Object?> data;
  List<Object?>? first;
  closed;
}

/// A $ref to a $dynamicAnchor reaches it as an $anchor does, wherever the schema is used.
class Linked {
  IgataOmittable<Object?> data;
  Linked? next;
}

/// So reached through this resource, the next node is still Linked; a $dynamicRef in its examples is data.
class StrictLinked {
  IgataOmittable<Object?> data;
  Linked? next;
  closed;
}

/// A property named default is a schema: the $dynamicRef its $ref reaches is found.
class DefaultTree {
  IgataOmittable<Object?> data;
  List<DefaultTree>? default$; // 'default'
}

/// Children reached through a property named default.
typedef DefaultChildren = List<DefaultTree>;

/// So reached through this resource, its children are strict trees.
class StrictDefaultTree {
  IgataOmittable<Object?> data;
  List<StrictDefaultTree>? default$; // 'default'
  closed;
}

/// A tree whose children's items are a $ref to a schema with the $dynamicRef in its allOf.
class LinkedTree {
  IgataOmittable<Object?> data;
  List<LinkedTree>? children;
}

typedef LinkedNode = LinkedTree;

/// So reached through this resource, they are strict trees.
class StrictLinkedTree {
  IgataOmittable<Object?> data;
  List<StrictLinkedTree>? children;
  closed;
}
