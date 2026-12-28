class Payment {
  required PaymentMethod method;
  String? iban;
}

enum PaymentMethod {
  card('card'),
  bank('bank'),
}

/// The if of an allOf member is read with what the $ref beside it admits.
sealed class BankPayment { // oneOf
  BankPaymentObject1,
  BankPaymentObject2,
}

class BankPaymentObject1 implements BankPayment {
  String get method => 'bank';
  required String iban;
}

class BankPaymentObject2 implements BankPayment {
  String get method => 'card';
  String? iban;
}

enum Color {
  red('red'),
  green('green'),
  blue('blue'),
}

/// So is the not of one.
enum CoolColor {
  green('green'),
  blue('blue'),
}

typedef MaybeTags = List<String>?;

enum TagsItem {
  a('a'),
  b('b'),
}

/// Without null, the target's if is decided.
typedef Tags = List<TagsItem>;
