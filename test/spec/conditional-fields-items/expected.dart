class Line {
  required String id;
}

/// The items of a property's list.
class Order {
  String? kind;
  List<OrderLinesItem>? lines;
}

class OrderLinesItem {
  required String id;
  IgataOmittable<Object?> note;
}

typedef Rows = List<Line>;

class LinesItem {
  required String id;
  IgataOmittable<Object?> group;
}

/// The items of the list itself.
typedef Lines = List<LinesItem>;

class BesideRefItem {
  required String id;
  IgataOmittable<Object?> group;
}

/// Beside a reference to a list whose items drop the key.
typedef BesideRef = List<BesideRefItem>;

/// Beside one whose items have it.
typedef KnownBesideRef = Lines;

class InAllOfItem {
  required String id;
  IgataOmittable<Object?> group;
}

/// So beside one in an allOf.
typedef InAllOf = List<InAllOfItem>;

/// And where then is a schema that ignores its own: of the same items, one class.
typedef ThenRef = List<LinesItem>;

typedef Anything = List<Object?>;

/// Beside one whose items are any value, which hold the key.
typedef BesideAnything = Anything;

class StockValue {
  required String id;
  IgataOmittable<Object?> floor;
  IgataOmittable<Object?> shelf;
}

/// The values of a map, of every key and of one.
typedef Stock = Map<String, StockValue>;

/// A key it requires has what is said of it, the others what is said of them.
class Shop {
  required ShopMain main;
  Map<String, ShopValue> additionalProperties;
}

class ShopMain {
  required String id;
  IgataOmittable<Object?> floor;
}

class ShopValue {
  required String id;
  IgataOmittable<Object?> shelf;
}

class Kiosk {
  required Line main;
  Map<String, Line> additionalProperties;
}

/// And in a property.
class Mall {
  String? kind;
  MallShop? shop;
}

class MallShop {
  required MallShopMain main;
  Map<String, Line> additionalProperties;
}

class MallShopMain {
  required String id;
  IgataOmittable<Object?> floor;
}

/// A property the schema that is not read names by a pattern.
class Address {
  String? kind;
  AddressLine? line;
}

class AddressLine {
  required String id;
  IgataOmittable<Object?> zip;
}

/// By position.
///
/// Min items: `2`
class Pair(Line item1, PairItem2 item2);

class PairItem2 {
  required String id;
  IgataOmittable<Object?> second;
}

/// Keys the items have add nothing.
class Known {
  String? kind;
  List<Line>? lines;
}

/// A schema whose items are itself.
class Tree {
  String? kind;
  TreeChildren? children;
}

class TreeChildrenItem {
  String? kind;
  TreeChildren? children;
  IgataOmittable<Object?> rank;
}

typedef TreeChildren = List<TreeChildrenItem>;
