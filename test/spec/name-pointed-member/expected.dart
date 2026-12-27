/// Members reached by a pointer before their unions are named as in these.
class Holder {
  PaymentObject2? bank;
  PaymentCard? card;
  Payment? payment;
  ShapeSolidObject1? nested;
  LineItem2? end;
  Line? line;
  FeeObject2? rate;
  Fee? fee;
  PartRoot? root;
}

class PaymentObject2 implements Payment {
  required String iban;
}

/// Card
class PaymentCard implements Payment {
  required String number;
}

sealed class Payment { // oneOf
  PaymentCard,
  PaymentObject2,
}

class ShapeSolidObject1 {
  required num edge;
}

class LineItem2 {
  num? x;
}

/// Min items: `2`
class Line(String item1, LineItem2 item2);

class FeeObject2 implements Fee {
  required num rate;
}

sealed class Fee { // oneOf
  FeeString(String),
  FeeObject2,
}

/// Root
class PartRoot {
  int? depth;
}

/// Not one its union has as another schema, nor one inside a member without a title.
class Others {
  $1? beside;
  Plan? plan;
  IgataOmittable<$2?> orNull;
  $3? inside;
  $0? shared;
  Code? code;
}

class $1 {
  required String d;
}

sealed class Plan { // oneOf
  PlanObject1,
  PlanObject2,
}

class PlanObject1 implements Plan {
  String? k;
  required String c;
}

class PlanObject2 implements Plan {
  String? k;
  required String d;
}

class $2 {
  String? to;
}

class $3 {
  num? e;
}

enum $0 {
  a('a'),
  b('b'),
}

sealed class Code { // oneOf
  CodeString,
  CodeObject2,
}

enum CodeString implements Code {
  a('a'),
}

class CodeObject2 implements Code {
  String? f;
}
