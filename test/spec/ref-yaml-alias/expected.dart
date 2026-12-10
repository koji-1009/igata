class Money {
  int? amount;
}

class Price {
  int? amount;
}

/// A $ref names the component it points to, also where that component is a YAML alias of another.
class Order {
  Price? price;
  Money? total;
}

enum Currency {
  eur('EUR'),
  usd('USD'),
}

enum Code {
  eur('EUR'),
  usd('USD'),
}

/// A schema resource ($id) that is a YAML alias of another is that one resource.
class Wallet {
  Currency? currency;
}
