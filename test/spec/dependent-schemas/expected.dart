/// A key present asks what its schema asks, here another key: a class without the key, and one as the schema says.
sealed class Required { // anyOf
  RequiredObject1,
  RequiredObject2,
}

class RequiredObject1 implements Required {
  String? b;
  absent 'a';
}

class RequiredObject2 implements Required {
  String? a;
  required String b;
}

/// So when its schema types keys too; other kinds the type names pass.
sealed class Typed { // anyOf, or null
  TypedObject1,
  TypedObject2,
}

class TypedObject1 implements Typed {
  Map<String, Object?> additionalProperties;
  absent 'card';
}

class TypedObject2 implements Typed {
  String? card;
  required String billing;
}

/// A title of the key's schema names the class with the key.
sealed class Titled { // anyOf
  TitledObject1,
  TitledNumbered,
}

class TitledObject1 implements Titled {
  IgataOmittable<Object?> expiry;
  absent 'number';
}

/// Numbered
class TitledNumbered implements Titled {
  String? number;
  required String expiry;
}

/// A schema no object with the key matches leaves the key out.
class Closed {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// A schema every object matches asks nothing.
class Open {
  String? a;
}

/// A schema of a key is located under dependentSchemas.
sealed class Located { // anyOf
  LocatedObject1,
  LocatedObject2,
}

class LocatedObject1 implements Located {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class LocatedObject2 implements Located {
  String? b;
}

/// Each object has the key and is as its schema says; null, which is no object, stays.
class Billed { // or null
  required String card;
  required String billing;
}

class Billing implements BilledOrCode {
  required String card;
  required String billing;
}

/// So do strings, here beside a schema that says of objects all this one does.
sealed class BilledOrCode { // oneOf
  Billing,
  BilledOrCodeString(String),
}

sealed class Payment implements PaidOrCode { // oneOf, discriminator 'card'
  PaymentObject1 = 'debit',
  PaymentObject2 = 'credit',
}

class PaymentObject1 implements Payment {
  required String debit;
  required Object? card;
}

class PaymentObject2 implements Payment {
  required String credit;
  required Object? card;
}

/// The oneOf, which admits no string, is not asked of one, nor is the length; the discriminator names none.
///
/// Min properties: `3`
sealed class PaymentOrCode { // oneOf, discriminator 'card'
  PaymentOrCodeObject1 = 'debit',
  PaymentOrCodeObject2 = 'credit',
  PaymentOrCodeString(String),
}

class PaymentOrCodeObject1 implements PaymentOrCode {
  required String card;
  required String debit;
}

class PaymentOrCodeObject2 implements PaymentOrCode {
  required String card;
  required String credit;
}

/// A union the key names is one variant, beside the strings.
sealed class PaidOrCode { // oneOf
  Payment,
  PaidOrCodeString(String),
}

sealed class Coded { // oneOf
  CodedObject1,
  CodedString(String),
}

class CodedObject1 implements Coded {
  String? base;
}

/// In a oneOf member that refers to a schema too, the discriminator names no string either.
sealed class PaidOrCount { // oneOf
  PaidOrCountObject1,
  PaidOrCountString(String),
  PaidOrCountInt(int),
}

/// Min properties: `3`
sealed class PaidOrCountObject1 implements PaidOrCount { // oneOf, discriminator 'card'
  PaidOrCountObject1Object1 = 'debit',
  PaidOrCountObject1Object2 = 'credit',
}

class PaidOrCountObject1Object1 implements PaidOrCountObject1 {
  String? base;
  required String debit;
  required Object? card;
}

class PaidOrCountObject1Object2 implements PaidOrCountObject1 {
  String? base;
  required String credit;
  required Object? card;
}

/// Every string passes both members of the oneOf, which is not asked of one.
sealed class ChosenOrCode { // oneOf
  ChosenOrCodeObject1,
  ChosenOrCodeObject2,
  ChosenOrCodeString(String),
}

class ChosenOrCodeObject1 implements ChosenOrCode {
  required Object? card;
  required Object? debit;
  absent 'credit';
}

class ChosenOrCodeObject2 implements ChosenOrCode {
  required Object? card;
  required Object? credit;
  absent 'debit';
}

/// A oneOf with a member that is every string says nothing of strings: they stay as it has them.
sealed class CodeOrBilled { // oneOf
  CodeOrBilledString(String),
  CodeOrBilledObject2,
}

class CodeOrBilledObject2 implements CodeOrBilled {
  required Object? card;
  required Object? billing;
}

/// No object is as the key asks.
typedef Code = String;

/// Of the values listed, those that are no objects stay.
enum Listed { // or null
  none('none'),
  value2(<String, Object?>{'card': 'b', 'billing': 'c'}),
}

sealed class TitledOrCode { // oneOf
  TitledOrCodePaid,
  TitledOrCodeString(String),
}

/// Paid
///
/// The key's schema documents the objects, not the strings.
class TitledOrCodePaid implements TitledOrCode {
  String? billing;
  required Object? card;
}

typedef SameTitledOrCode = TitledOrCode;

class Billable {
  String? billing;
}

sealed class ReferredOrCode { // oneOf
  ReferredOrCodeObject1,
  ReferredOrCodeString(String),
}

/// So does what is beside a reference.
class ReferredOrCodeObject1 implements ReferredOrCode {
  String? billing;
  required Object? card;
}

sealed class CasedOrCode { // oneOf
  CasedOrCodeObject1,
  CasedOrCodeString(String),
}

/// The objects, in both cases of the other key.
sealed class CasedOrCodeObject1 implements CasedOrCode { // anyOf
  CasedOrCodeObject1Object1,
  CasedOrCodeObject1Object2,
}

class CasedOrCodeObject1Object1 implements CasedOrCodeObject1 {
  String? billing;
  required Object? card;
  absent 'note';
}

class CasedOrCodeObject1Object2 implements CasedOrCodeObject1 {
  String? billing;
  required Object? card;
  required Object? by;
}

sealed class EitherOrCode { // oneOf
  EitherOrCodeObject1,
  EitherOrCodeString(String),
}

/// So where they are a union.
sealed class EitherOrCodeObject1 implements EitherOrCode { // oneOf
  EitherOrCodeObject1Object1,
  EitherOrCodeObject1Object2,
}

class EitherOrCodeObject1Object1 implements EitherOrCodeObject1 {
  required Object? card;
  required Object? debit;
  absent 'credit';
}

class EitherOrCodeObject1Object2 implements EitherOrCodeObject1 {
  required Object? card;
  required Object? credit;
  absent 'debit';
}

enum ListedOrCode {
  none('none'),
  value2(<String, Object?>{'card': 'b', 'billing': 'c'}),
}

/// Both ask id and created where number is there, which 3.1 then has both ways; without number, a view leaves them out: id is not sent, created is not returned.
sealed class Card { // anyOf
  CardObject1,
  CardObject2,
}

class CardObject1 implements Card {
  String? id;
  absent 'number';
}

class CardObject2 implements Card {
  String? number;
  required String id;
  required String created;
}

/// Both ask id and created where number is there, which 3.1 then has both ways; without number, a view leaves them out: id is not sent, created is not returned.
sealed class CardInput { // anyOf
  CardInputObject1,
  CardInputObject2,
}

class CardInputObject1 implements CardInput {
  String? created;
  absent 'number';
}

class CardInputObject2 implements CardInput {
  String? number;
  required String id;
  required String created;
}

// POST /cards
mutation postCards: PostCardsOperation -> PostCardsResult {
  CardInput? body; // application/json
  /// ok
  200 PostCardsResult200: Card (application/json);
  unexpected PostCardsResultUnexpected;
  other PostCardsResultOther;
  future PostCardsResultFuture;
  dataOrThrow: Card;
  dataOrNull: Card?;
}
