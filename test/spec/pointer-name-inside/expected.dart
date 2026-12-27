/// Its write view has drawer before Sale is reached: size is named after the read view.
class Till {
  Sale? log;
  TillDrawer? drawer;
}

class Sale {
  TillDrawer? from;
}

class TillDrawer {
  String? id;
  TillDrawerSize? size;
}

enum TillDrawerSize {
  s('s'),
  m('m'),
}

/// Its write view has drawer before Sale is reached: size is named after the read view.
class TillInput {
  TillDrawerInput? drawer;
}

class TillDrawerInput {
  TillDrawerSize? size;
}

class SaleInput {
  TillDrawerInput? from;
}

class Shop {
  Order? last;
  ShopAddress? address;
  ShopSize? size;
  /// Inherits geo, which is named after address, where it is written.
  ShopOld? old;
  ShopBase? base;
  ShopHome? home;
}

/// Reaches into Shop while that is lowered: what it reaches is named after its place there.
class Order {
  ShopAddressGeo? at;
  ShopAddress? to;
  ShopSize? box;
  OrderOwn? own;
  ShopHome? from;
}

class ShopAddressGeo {
  num? x;
}

class ShopAddress {
  String? city;
  ShopAddressGeo? geo;
}

enum ShopSize {
  s('s'),
  m('m'),
}

class OrderOwn {
  required String id;
  ShopBasePlan? plan;
}

class ShopBasePlan {
  num? y;
}

class ShopHome {
  String? no;
}

/// Inherits geo, which is named after address, where it is written.
class ShopOld {
  String? until;
  String? city;
  ShopAddressGeo? geo;
}

class ShopBase {
  ShopBasePlan? plan;
}
