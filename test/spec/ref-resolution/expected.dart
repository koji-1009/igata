class IdRes {
  String? p;
}

/// A pointer into a schema with $id resolves the $refs there against it.
typedef PathRef = String;

class IdList {
  num? q;
}

/// Through arrays too.
typedef ItemRef = num;

typedef Plain = bool;

/// A $dynamicRef to a plain $anchor is a $ref.
typedef ToPlain = Plain;

/// A $dynamicAnchor is a name a $ref can reach.
class Node {
  Node? next;
}

/// A $dynamicRef no other $dynamicAnchor can answer is a $ref: here to the schema itself, which is then a class that holds its value.
class List2(List<List2>);

/// So is one with a pointer.
class Pointer {
  Node? p;
}

typedef A = Map<String, Object?>;

class B {
  B? x;
}

/// A cycle among schemas expanded inline gets a name.
class Tree {
  String? value;
  List<Tree>? children;
}
