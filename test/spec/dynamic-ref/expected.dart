/// A tree whose nodes are what the outermost resource with a node anchor says.
class Tree {
  IgataOmittable<Object?> data;
  List<Tree>? children;
}

/// Reached through this resource, the tree's nodes are strict trees.
class StrictTree {
  IgataOmittable<Object?> data;
  List<StrictTree>? children;
  closed;
}

/// And here, labeled trees.
class Labeled {
  required String label;
  IgataOmittable<Object?> data;
  List<Labeled>? children;
}

/// A $dynamicRef whose first target is a plain $anchor is a $ref.
class PlainTree {
  List<PlainTree>? children;
}

/// So through a resource with a node $dynamicAnchor too, its nodes are plain trees.
class Overlay {
  String? tag;
  List<PlainTree>? children;
}

/// Trees reached from the document have trees for nodes.
typedef Forest = List<Tree>;
