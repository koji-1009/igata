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
