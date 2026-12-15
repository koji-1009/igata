class Order {
  User? buyer;
  Shipment? shipment;
}

class User {
  int? id;
  String? name;
}

class Shipment {
  User? recipient;
}

class OrderInput {
  UserInput? buyer;
  ShipmentInput? shipment;
}

class UserInput {
  String? name;
}

class ShipmentInput {
  UserInput? recipient;
}

// POST /orders
mutation createOrder: CreateOrderOperation -> CreateOrderResult {
  required OrderInput body; // application/json
  /// Created.
  201 CreateOrderResult201: Order (application/json);
  unexpected CreateOrderResultUnexpected;
  other CreateOrderResultOther;
  future CreateOrderResultFuture;
  dataOrThrow: Order;
  dataOrNull: Order?;
}
