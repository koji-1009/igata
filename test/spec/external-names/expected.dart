typedef Order = String;

/// A schema in another file that no component names is named after its file or the last token of the pointer into it; a taken name gets a number. The same file is one type however often it is used.
class Box {
  Order2? a;
  Order2? b;
  LineItem? c;
  OrderStatus? d;
  Order3? e;
  Tally? f;
  Amount? g;
  Price? h;
}

typedef Order2 = Map<String, Object?>;

typedef LineItem = int;

enum OrderStatus {
  open('open'),
  closed('closed'),
}

typedef Order3 = bool;

typedef Tally = int;

typedef Amount = int;

/// A title next to the $ref still makes it the file's name.
typedef Price = num;

/// Not only a $ref, so it does not name order-status.yml.
typedef Status = OrderStatus;

/// Only a $ref, as Tally is; the first such component gives the name.
typedef Total = Tally;
