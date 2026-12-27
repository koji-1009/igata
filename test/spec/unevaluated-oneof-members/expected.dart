class Card {
  String get kind => 'card';
  required String number;
}

class Bank {
  String get kind => 'bank';
  required String iban;
}

/// Each member of the oneOf is a variant, closed by unevaluatedProperties.
sealed class Payment { // oneOf
  PaymentObject1,
  PaymentObject2,
}

class PaymentObject1 implements Payment {
  String get kind => 'card';
  required String number;
  closed;
}

class PaymentObject2 implements Payment {
  String get kind => 'bank';
  required String iban;
  closed;
}
