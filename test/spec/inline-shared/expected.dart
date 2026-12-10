/// A $ref to a schema inside a later component: that component is declared first, and the schema is the class made in it, named where it is.
class Order {
  CustomerAddress? shipTo;
}

class Customer {
  CustomerAddress? address;
}

class CustomerAddress {
  String? city;
}

/// allOf brings in a component's property: its schema is the class made there.
class Vip {
  CustomerAddress? address;
  int? level;
}

/// What is sent differs by the readOnly id, not the inner object: the write view has the same inner class.
class Account {
  String? id;
  AccountOwner? owner;
}

class AccountOwner {
  String? name;
}

/// What is sent differs by the readOnly id, not the inner object: the write view has the same inner class.
class AccountInput {
  AccountOwner? owner;
}
