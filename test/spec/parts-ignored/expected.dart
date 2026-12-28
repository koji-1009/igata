/// An if in the else of another is read with the values of that else.
sealed class Payment { // oneOf
  PaymentObject1,
  PaymentObject2,
}

class PaymentObject1 implements Payment {
  String get type => 'card';
  required String number;
}

sealed class PaymentObject2 implements Payment { // oneOf
  PaymentObject2Object1,
  PaymentObject2Object2,
}

class PaymentObject2Object1 implements PaymentObject2 {
  String get type => 'bank';
  required String iban;
}

class PaymentObject2Object2 implements PaymentObject2 {
  String get type => 'cash';
}

/// So where else holds for every value.
sealed class Transfer { // oneOf
  TransferObject1,
  TransferObject2,
}

class TransferObject1 implements Transfer {
  String get type => 'bank';
  required String iban;
}

class TransferObject2 implements Transfer {
  String get type => 'cash';
}

/// A not in then that no Dart type says is ignored alone.
sealed class Party { // oneOf
  PartyObject1,
  PartyObject2,
}

class PartyObject1 implements Party {
  String get kind => 'person';
  required String name;
}

class PartyObject2 implements Party {
  String get kind => 'company';
  required String vat;
}

class Strict {
  required String x;
}

/// Whether then is read already changes nothing.
sealed class After { // oneOf
  AfterObject1,
  AfterObject2,
}

class AfterObject1 implements After {
  String get kind => 'a';
  required String x;
}

class AfterObject2 implements After {
  String get kind => 'b';
}

/// Nor that it is read later.
sealed class Before { // oneOf
  BeforeObject1,
  BeforeObject2,
}

class BeforeObject1 implements Before {
  String get kind => 'a';
  required String x;
}

class BeforeObject2 implements Before {
  String get kind => 'b';
}

class StrictLater {
  required String x;
}

/// A not that the member's then cannot say alone is read with the whole schema.
sealed class Parcel { // oneOf
  ParcelObject1,
  ParcelObject2,
}

class ParcelObject1 implements Parcel {
  String get type => 'box';
  String get size => 'l';
}

class ParcelObject2 implements Parcel {
  String get type => 'letter';
  required ParcelObject2Size size;
}

enum ParcelObject2Size {
  s('s'),
  l('l'),
}

/// So is a not in if, where Dart types say the values it does not admit; the if in else, without an else, is ignored.
sealed class NotEmpty { // anyOf
  NotEmptyObject1,
  NotEmptyObject2,
}

class NotEmptyObject1 implements NotEmpty {
  required String name;
  required String x;
}

class NotEmptyObject2 implements NotEmpty {
  NotEmptyObject2Name? name;
  String? x;
  IgataOmittable<Object?> zip;
}

enum NotEmptyObject2Name {
  $(''),
}

/// The keys an if in an ignored then declares are fields too.
class Nested {
  String? kind;
  IgataOmittable<Object?> size;
  IgataOmittable<Object?> depth;
}

sealed class Account { // oneOf
  AccountObject1,
  AccountObject2,
}

class AccountObject1 implements Account {
  String get type => 'card';
  required String number;
}

class AccountObject2 implements Account {
  String get type => 'bank';
}

typedef Saved = Account;

/// Not lists of other items.
typedef Cells = List<String>;

/// An if that a member reads alone, and the whole schema does not read better, is as the member reads it.
sealed class Mode { // anyOf
  ModeObject2,
  ModeString(String),
}

class ModeObject2 implements Mode {
  int? level;
}

/// So is one in the else of another.
sealed class ModeOrNot { // oneOf
  ModeOrNotBool,
  ModeOrNotVariant2,
}

enum ModeOrNotBool implements ModeOrNot {
  true$(true),
}

sealed class ModeOrNotVariant2 implements ModeOrNot { // anyOf
  ModeOrNotVariant2Object2,
  ModeOrNotVariant2String(String),
}

class ModeOrNotVariant2Object2 implements ModeOrNotVariant2 {
  int? level;
}

/// Lists that meet as one list, in the else of another too.
typedef Rows = List<String>;

/// The numbers but the integers no Dart type says: the strings are left out alone.
sealed class Fractions { // oneOf
  FractionsMap(Map<String, Object?>),
  FractionsNum(num),
  FractionsBool(bool),
}
