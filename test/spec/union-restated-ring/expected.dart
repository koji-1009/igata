class Order {
  String? number;
  ItemBody? next;
}

class Item {
  String? name;
  ShopBody? next;
}

class Shop {
  String? city;
  Order? next;
}

typedef ShopBody = Shop;

typedef ItemBody = Item;

/// Its next is an Item, as an ItemBody is one: it is an Order, as each body in the ring is what it restates.
typedef OrderBody = Order;
