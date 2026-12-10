class Item {
  String? name;
  Item? parent;
}

class Folder {
  Folder? parent;
  String? name;
}

class Leaf {
  Leaf? parent;
}

typedef Branch = Leaf;

class Base {
  Node? next;
}

typedef Node = Base;
