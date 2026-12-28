/// A 3.0 Schema Object has no if / then / else: they say nothing, so address is never required.
class Delivery {
  DeliveryMethod? method;
  String? address;
}

enum DeliveryMethod {
  ship('ship'),
  pickup('pickup'),
}
