/// A tree through $dynamicRef, so the document has a $dynamicAnchor.
class Category {
  List<Category>? children;
}

/// Price is a YAML alias of this node, the same schema under another name.
class Money {
  required String amount;
  required String currency;
}

/// Price is a YAML alias of this node, the same schema under another name.
class Price {
  required String amount;
  required String currency;
}

/// A $ref to a component names that component, though another component is the same YAML node.
class Product {
  Price? price;
}
