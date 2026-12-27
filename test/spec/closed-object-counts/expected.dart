/// minProperties 1 on a closed object with one property requires it.
///
/// Min properties: `1`
class One {
  required OnePrScan prScan; // 'pr_scan'
  closed;
}

enum OnePrScan {
  enabled('enabled'),
  disabled('disabled'),
}

/// With two, a class requiring each.
///
/// Min properties: `1`
sealed class Either { // anyOf
  EitherObject1,
  EitherObject2,
}

class EitherObject1 implements Either {
  required String a;
  String? b;
  closed;
}

class EitherObject2 implements Either {
  String? a;
  required String b;
  closed;
}

/// minProperties 2 of three properties is a class for each two of them, which it requires.
///
/// Min properties: `2`
sealed class TwoOfThree { // anyOf
  TwoOfThreeObject1,
  TwoOfThreeObject2,
  TwoOfThreeObject3,
}

class TwoOfThreeObject1 implements TwoOfThree {
  required String a;
  required String b;
  String? c;
  closed;
}

class TwoOfThreeObject2 implements TwoOfThree {
  required String a;
  String? b;
  required String c;
  closed;
}

class TwoOfThreeObject3 implements TwoOfThree {
  String? a;
  required String b;
  required String c;
  closed;
}

/// Required properties count: b, c or both must be there too, a class requiring each.
///
/// Min properties: `2`
sealed class PastRequired { // anyOf
  PastRequiredObject1,
  PastRequiredObject2,
}

class PastRequiredObject1 implements PastRequired {
  required String a;
  required String b;
  String? c;
  closed;
}

class PastRequiredObject2 implements PastRequired {
  required String a;
  String? b;
  required String c;
  closed;
}

/// maxProperties 1 of two is a class with each alone, optional.
///
/// Max properties: `1`
sealed class AtMostOne { // anyOf
  AtMostOneObject1,
  AtMostOneObject2,
}

class AtMostOneObject1 implements AtMostOne {
  String? a;
  absent 'b';
  closed;
}

class AtMostOneObject2 implements AtMostOne {
  String? b;
  absent 'a';
  closed;
}

/// maxProperties 2 beside one required property leaves room for one optional property: a class for each, the other absent.
///
/// Max properties: `2`
sealed class RequiredAtMost { // anyOf
  RequiredAtMostObject1,
  RequiredAtMostObject2,
}

class RequiredAtMostObject1 implements RequiredAtMost {
  required String a;
  String? b;
  absent 'c';
  closed;
}

class RequiredAtMostObject2 implements RequiredAtMost {
  required String a;
  String? c;
  absent 'b';
  closed;
}

/// Both bounds together: exactly one of them is there, a class requiring each alone.
///
/// Min properties: `1`
/// Max properties: `1`
sealed class Exactly { // anyOf
  ExactlyObject1,
  ExactlyObject2,
}

class ExactlyObject1 implements Exactly {
  required String a;
  absent 'b';
  closed;
}

class ExactlyObject2 implements Exactly {
  required String b;
  absent 'a';
  closed;
}

/// minProperties past the properties admits nothing.
typedef TooMany = Never;

/// maxProperties below the required ones admits nothing.
typedef TooFew = Never;

/// Nor does minProperties above maxProperties.
typedef Contradictory = Never;

/// Nor minProperties past the names propertyNames lists.
typedef NamesTooFew = Never;

/// Such a member adds nothing to a union.
typedef TooFewOrText = String;

typedef TooFewEither = Never;

/// Bounds the required properties meet change nothing.
///
/// Min properties: `1`
/// Max properties: `2`
class Loose {
  required String a;
  String? b;
  closed;
}

/// An open object can have any other key: a maxProperties as many as its properties leaves room for all of them, and minProperties says nothing.
///
/// Min properties: `1`
/// Max properties: `1`
class Open {
  String? a;
}

/// maxProperties 6 of thirteen properties would make more than 1000 classes: it is not read, with a note.
///
/// Max properties: `6`
class ManySets {
  String? a;
  String? b;
  String? c;
  String? d;
  String? e;
  String? f;
  String? g;
  String? h;
  String? i;
  String? j;
  String? k;
  String? l;
  String? m;
  closed;
}

/// So is minProperties 7 of thirteen.
///
/// Min properties: `7`
class ManyAsked {
  String? a;
  String? b;
  String? c;
  String? d;
  String? e;
  String? f;
  String? g;
  String? h;
  String? i;
  String? j;
  String? k;
  String? l;
  String? m;
  closed;
}
