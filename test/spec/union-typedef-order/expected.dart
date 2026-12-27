sealed class Node { // anyOf
  NodeString(String),
  NodeTree(Tree),
  NodeList(List<Node>),
}

typedef Tree = List<Node>;

sealed class Vertex { // anyOf
  VertexString(String),
  VertexWood(Wood),
  VertexList(List<Vertex>),
}

typedef Wood = List<Vertex>;

sealed class Box { // anyOf
  BoxObject1,
  BoxObject2,
}

class BoxObject1 implements Box {
  Boxes? in$; // 'in'
}

typedef Boxes = List<Box>;

class BoxObject2 implements Box {
  List<Box>? in$; // 'in'
}

class Full {
  List<Item>? children;
  IgataOmittable<Object?> data;
}

typedef Item = Full;

typedef Items = List<Item>;

class Order {
  String? buyer;
}

class Shop {
  String? name;
  ShopRecent? recent;
}

sealed class ShopRecent { // anyOf
  ShopRecentList(List<Object?>),
  ShopRecentString(String),
}

typedef Orders = List<Order>;

class Person implements PersonOrString {
  PersonOrString? head;
}

sealed class PersonOrString { // oneOf
  Person,
  PersonOrStringString(String),
}

typedef Boss = Person;
