sealed class Node { // anyOf, or null
  NodeString(String),
  NodeTree(List<Node?>),
  NodeList(List<Node?>),
}

typedef Tree = List<Node?>?;

sealed class Vertex { // anyOf, or null
  VertexString(String),
  VertexWood(List<Vertex?>),
  VertexList(List<Vertex?>),
}

typedef Wood = List<Vertex?>?;

class Person implements PersonOrString {
  PersonOrString? head;
}

sealed class PersonOrString { // oneOf
  Person,
  PersonOrStringString(String),
}

typedef Boss = Person;

class Leaf implements LeafOrInt {
  LeafOrInt? up;
}

sealed class LeafOrInt { // oneOf
  Leaf,
  LeafOrIntInt(int),
}

typedef Twice = Leaf;

class Item implements ItemOrBool {
  ItemOrBool? of;
}

sealed class ItemOrBool { // oneOf
  Item,
  ItemOrBoolBool(bool),
}

typedef Narrow = Item;

class Order {
  String? buyer;
}

class Shop {
  String? name;
  ShopRecent? recent;
  ShopByDay? byDay;
}

sealed class ShopRecent { // anyOf
  ShopRecentList(List<Object?>),
  ShopRecentString(String),
}

sealed class ShopByDay { // anyOf
  ShopByDayMap(Map<String, Object?>),
  ShopByDayString(String),
}

typedef Orders = List<Order>;

typedef Days = Map<String, Orders>;

class Part {
  Parts? once;
}

typedef Parts = List<Part>;

sealed class Leg { // oneOf
  LegString(String),
  LegLegs(Legs),
}

typedef Legs = List<Leg>;

class Tags(Map<String, Root>);

typedef Root = Tags;

class Link {
  IgataOmittable<String?> to;
}

/// No value but null: any other would be in both.
typedef Void = Null;

typedef MaybeText = String?;

class Note {
  IgataOmittable<MaybeTextOrInt?> a;
}

sealed class MaybeTextOrInt { // oneOf
  MaybeTextOrIntMaybeText(String),
  MaybeTextOrIntInt(int),
}
