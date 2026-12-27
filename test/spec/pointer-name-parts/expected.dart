/// Made in two cases, each with address: that is named after the first.
sealed class Shop { // oneOf
  ShopObject1,
  ShopObject2,
}

class ShopObject1 implements Shop {
  Order? last;
  ShopObject1Address? address;
  required String a;
  absent 'b';
}

class Order {
  ShopObject1Address? to;
}

class ShopObject1Address {
  String? x;
}

class ShopObject2 implements Shop {
  Order? last;
  ShopObject1Address? address;
  required String b;
  absent 'a';
}

/// Its yard is of two schemas, its base has the keys of a member, and its rows an item.
class Depot {
  Trip? last;
  DepotBase? base;
  List<DepotRowsItem>? rows;
  DepotYard? yard;
}

class Trip {
  DepotYardGeo? geo;
  TripFrom? from;
  DepotRowsItem? row;
}

class DepotYardGeo {
  String? x;
}

class TripFrom {
  DepotBasePlan? plan;
}

class DepotBasePlan {
  String? y;
}

class DepotRowsItem {
  String? z;
}

class DepotBase {
  String? n;
  DepotBasePlan? plan;
}

class DepotYard {
  required DepotYardGeo geo;
}

/// No read view has mode: it is named after its place in the write view.
typedef Login = Map<String, Object?>;

/// No read view has mode: it is named after its place in the write view.
class LoginInput {
  GateInputLockMode? mode;
}

class Gate {
  Login? back;
}

enum GateInputLockMode {
  a('a'),
  b('b'),
}

class GateInput {
  LoginInput? back;
  GateInputLock? lock;
}

class GateInputLock {
  GateInputLockMode? mode;
}
