/// No keyword of then says a type: base64 is text, format says no bytes in 3.1, and no string is a double.
class Note {
  required String kind;
  String? image;
  String? file;
  String? size;
}

/// A then that says only a format is not read, though if reads the values of kind.
class Message {
  required MessageKind kind;
  String? to;
}

enum MessageKind {
  mail('mail'),
  sms('sms'),
}

/// One that says which view has a property is.
sealed class Draft { // oneOf
  DraftObject1,
  DraftObject2,
}

class DraftObject1 implements Draft {
  String get kind => 'draft';
  String? sentAt;
}

class DraftObject2 implements Draft {
  String get kind => 'sent';
  String? sentAt;
}

/// One that says which view has a property is.
sealed class DraftInput { // oneOf
  DraftInputObject1,
  DraftInputObject2,
}

class DraftInputObject1 implements DraftInput {
  String get kind => 'draft';
}

class DraftInputObject2 implements DraftInput {
  String get kind => 'sent';
  String? sentAt;
}

/// So is one that says a double.
sealed class Amount { // oneOf
  AmountObject1,
  AmountObject2,
}

class AmountObject1 implements Amount {
  String get unit => 'kilo';
  required double amount;
}

class AmountObject2 implements Amount {
  String get unit => 'each';
  required num amount;
}

/// Of a number it says one, for values no Dart type tells apart: ignored with a warning.
typedef Price = num;
