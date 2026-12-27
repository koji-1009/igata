/// Reaches into Inn and holds it: it is left out beside a member that admits its every value, also of unions met.
class Stay {
  String? at;
  Inn? inn;
}

class Inn {
  String? name;
  InnLast? last;
}

sealed class InnLast { // anyOf
  InnLastObject2,
  InnLastString(String),
}

class InnLastObject2 implements InnLast {
  IgataOmittable<Object?> at;
  IgataOmittable<Object?> inn;
}

/// Reaches into Shop, whose unions have it as a member: they are as where Shop is first.
class Order {
  required String buyer;
  ShopAddress? to;
  /// Min length: `3`
  String? code;
  Tags? tags;
}

class Shop {
  String? name;
  ShopAddress? address;
  ShopRecent? recent;
  Order? last;
}

class ShopAddress {
  String? city;
}

sealed class ShopRecent { // anyOf
  Visit,
  ShopRecentObject3,
  ShopRecentObject4,
}

/// Holds Shop, and so its unions: no other member admits its values, and it stays, whichever is first.
class Visit implements ShopRecent {
  Shop? shop;
}

class ShopRecentObject3 implements ShopRecent {
  String? buyer;
  ShopAddress? to;
  String? code;
  Tags? tags;
}

typedef Tags = List<String>;

/// Does not hold an Order: its constraints stay.
///
/// Min properties: `2`
class ShopRecentObject4 implements ShopRecent {
  /// Min length: `3`
  IgataOmittable<Object?> x;
}
