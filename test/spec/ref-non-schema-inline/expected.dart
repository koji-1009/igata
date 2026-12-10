class Item {
  required num price;
  Shared? id;
}

typedef Shared = String;

typedef Price = num;

class Order {
  ShipTo? shipTo;
}

class ShipTo {
  String? city;
}
