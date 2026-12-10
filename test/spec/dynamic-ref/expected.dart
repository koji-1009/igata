/// A tree whose nodes are what the outermost resource with a node anchor says.
class Tree {
  Omittable<Object?> data;
  List<Tree>? children;
}

/// Reached through this resource, the tree's nodes are strict trees.
class StrictTree {
  Omittable<Object?> data;
  List<StrictTree>? children;
  closed;
}

/// And here, labeled trees.
class Labeled {
  required String label;
  Omittable<Object?> data;
  List<Labeled>? children;
}

/// Trees reached from the document have trees for nodes.
typedef Forest = List<Tree>;
