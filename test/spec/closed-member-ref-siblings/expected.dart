class Card {
  required String number;
}

/// A member closed by its own additionalProperties next to its $ref admits no key another member names.
sealed class Payment { // oneOf
  PaymentObject1,
  PaymentObject2,
}

class PaymentObject1 implements Payment {
  required String number;
  String? cvc;
  closed;
}

class PaymentObject2 implements Payment {
  required String iban;
}

class ClosedCard {
  String? number;
  closed;
}

typedef CardOnly = ClosedCard;

/// So does a member that is a $ref to another name of a closed schema.
sealed class PaymentByName { // oneOf
  PaymentByNameCardOnly(CardOnly),
  PaymentByNameObject2,
}

class PaymentByNameObject2 implements PaymentByName {
  required String iban;
}
