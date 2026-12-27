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

class Box {
  Boxes? in$; // 'in'
}

typedef Boxes = List<Box>;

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

/// The one class Box is, where the list comes first.
class Crate {
  Crates? in$; // 'in'
}

typedef Crates = List<Crate>;

/// Min items: `2`
class Step(String item1, Route item2);

/// The other tuple holds every Step, also where that comes first.
sealed class Route { // anyOf
  RouteList2,
  RouteInt(int),
}

/// Min items: `2`
class RouteList2(String item1, Object? item2) implements Route;

/// Min items: `2`
class Leg(String item1, Trip item2);

/// So does a list every Leg.
sealed class Trip { // anyOf
  TripList(List<Trip>),
  TripString(String),
}
