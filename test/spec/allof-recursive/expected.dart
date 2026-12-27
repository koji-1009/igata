class Item {
  String? name;
  Item? parent;
}

typedef Folder = Item;

class Leaf {
  Leaf? parent;
}

typedef Branch = Leaf;

class Base {
  Node? next;
}

typedef Node = Base;
