/// A schema in another file whose property points back into this document.
class Wishlist {
  CustomerBudget? budget;
}

/// A $ref to a component names that component, though another component is the same YAML node, also where another file reaches it.
class Customer {
  CustomerBudget? budget;
}

class CustomerBudget {
  Price? max;
}

/// Price is a YAML alias of this node, the same schema under another name.
typedef Price = String;

/// Price is a YAML alias of this node, the same schema under another name.
typedef Money = String;
