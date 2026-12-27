/// A $ref to a schema inside a later component: that component is declared first, and the schema is the class made in it, named where it is.
class Order {
  CustomerAddress? shipTo;
}

class Customer {
  CustomerAddress? address;
  CustomerTier? tier;
}

class CustomerAddress {
  String? city;
}

enum CustomerTier {
  gold('gold'),
  basic('basic'),
}

/// A property that states more of it makes another schema.
class Guest {
  /// The tier shown.
  GuestTier? tier;
  String? nick;
  CustomerAddress? address;
}

/// The tier shown.
enum GuestTier {
  gold('gold'),
  basic('basic'),
}

/// allOf brings in a component's property: its schema is the class made there.
class Vip {
  CustomerAddress? address;
  CustomerTier? tier;
  int? level;
}

/// What is sent differs by the readOnly id, not the inner object: the write view has the same inner class.
class Account {
  String? id;
  AccountOwner? owner;
  AccountState? state;
}

class AccountOwner {
  String? name;
}

enum AccountState {
  open('open'),
  closed('closed'),
}

/// What is sent differs by the readOnly id, not the inner object: the write view has the same inner class.
class AccountInput {
  AccountOwner? owner;
  AccountState? state;
}

enum ListOrdersSort {
  asc('asc'),
  desc('desc'),
}

// GET /orders
query listOrders: ListOrdersOperation -> ListOrdersResult {
  ListOrdersSort? sort; // query
  /// ok
  204 ListOrdersResult204;
  unexpected ListOrdersResultUnexpected;
  other ListOrdersResultOther;
  future ListOrdersResultFuture;
  dataOrThrow: void;
}

// GET /customers
query listCustomers: ListCustomersOperation -> ListCustomersResult {
  ListOrdersSort? sort; // query
  /// ok
  204 ListCustomersResult204;
  unexpected ListCustomersResultUnexpected;
  other ListCustomersResultOther;
  future ListCustomersResultFuture;
  dataOrThrow: void;
}
