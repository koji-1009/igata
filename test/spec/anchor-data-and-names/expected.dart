/// JSON Schemas as data. The example of an item is data, not a schema, so the $anchor in it names nothing.
typedef FieldSchemas = List<Map<String, Object?>>;

typedef Sku = String;

/// A component named default is a schema, so its $anchor is found.
typedef Default = String;

/// A property named default in an allOf member is a schema, so its $anchor is found.
class Branch {
  bool? default$; // 'default'
}

/// Schemas named default or example in $defs and definitions are schemas, so their $anchors are found.
typedef Settings = Map<String, Object?>;

/// $refs to an $anchor in a component, in a property named default, in a webhook named default, and in $defs and definitions.
class Order {
  Sku? sku;
  bool? isDefault;
  OrderEvent? event;
  String? settings;
  int? sample;
  Default? fallback;
}

class OrderEvent {
  String? id;
}

// POST default
webhook postDefault: PostDefaultWebhook -> PostDefaultWebhookResponse {
  OrderEvent? body; // application/json
  /// Received
  200 PostDefaultWebhookResponse200;
}
