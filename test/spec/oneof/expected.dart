class Cat implements Pet {
  required bool meow;
}

class Dog implements Pet {
  required bool bark;
}

sealed class Pet { // oneOf, discriminator 'kind'
  Cat = 'Cat',
  Dog = 'Dog',
}

sealed class IdOrName { // oneOf
  IdOrNameInt(int),
  IdOrNameString(String),
}

sealed class Payment { // oneOf
  PaymentCard,
  PaymentBankAccount,
}

/// card
class PaymentCard implements Payment {
  String get kind => 'card';
  String? number;
}

/// bank account
class PaymentBankAccount implements Payment {
  String get kind => 'bank';
  String? iban;
}
