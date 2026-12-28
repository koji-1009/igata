/// A maxItems is not typed, however large: the items are a list.
///
/// Max items: `100000`
typedef Huge = List<String>;

/// So is one of 9999.
///
/// Max items: `9999`
typedef AtLimit = List<String>;

/// Or of 10000.
///
/// Max items: `10000`
typedef PastLimit = List<String>;

/// Or one beside minItems.
///
/// Min items: `1`
/// Max items: `100000`
typedef NonEmptyHuge = List<String>;

/// Nor is a large minItems.
///
/// Min items: `10000`
typedef ManyRequired = List<String>;

/// A maxItems past prefixItems with items false admits no more items.
///
/// Max items: `100000`
typedef ClosedHuge = List<String>;

/// maxItems below minItems admits nothing, however large.
typedef ContradictionHuge = Never;

/// An if whose parts are lists of different items is ignored, with a warning.
typedef IfShortHuge = List<Object?>;

/// So without else, where the arrays if leaves out are any list.
typedef IfShortAtLimit = List<Object?>;

/// Whatever the maxItems in if.
typedef IfShortPastLimit = List<Object?>;

/// not reads maxItems: the longer arrays it leaves are a list, with no warning.
typedef NotShortHuge = List<String>;

/// So in a member of not.
typedef NotMemberHuge = List<String>;

/// An if that reaches its maxItems by a reference is ignored, with a warning.
typedef IfRefHuge = List<Object?>;

/// A minContains where every item matches is a length: not typed.
typedef ContainsMany = List<Object?>;

/// Nor is a maxContains.
typedef ContainsMost = List<String>;

/// Nor where unevaluatedItems leaves only the items contains matches.
typedef SoleMany = List<String>;

/// With maxContains too.
typedef SoleMost = List<String>;

/// patternProperties of one type beside additionalProperties false are a map of it: its keys are not typed.
typedef ManyPatternKeys = Map<String, String>;

/// Values that differ by key are `Map<String, Object?>`, with a note; propertyNames is ignored, with a warning.
typedef SharedPattern = Map<String, Object?>;

/// However few strings the pattern admits, patternProperties of one type are a map of it.
typedef KeysAtLimit = Map<String, String>;

/// Patterns of different types are `Map<String, Object?>`, with a note.
typedef PatternKeys = Map<String, Object?>;

/// Properties beside propertyNames are fields; propertyNames is ignored, with a warning.
class NameKeys {
  int? a00X; // 'a00-x'
  Map<String, String> additionalProperties;
}

/// propertyNames is ignored, with a warning, whatever its pattern.
typedef ManyNames = Map<String, String>;

/// So are patterns all keys must match.
typedef SharedNames = Map<String, String>;

class Base {
  String? id;
}

/// Each key of dependentRequired doubles the cases: a10 would make them 1024, so it is not read, with a note; those of a1 to a9 are a class without them and one with b. Nor is the schema of a11, but for the key it declares.
sealed class Dependent { // anyOf
  DependentObject1,
  DependentObject2,
}

class DependentObject1 implements Dependent {
  String? a10;
  String? b;
  String? id;
  IgataOmittable<Object?> c;
  absent 'a1';
  absent 'a2';
  absent 'a3';
  absent 'a4';
  absent 'a5';
  absent 'a6';
  absent 'a7';
  absent 'a8';
  absent 'a9';
}

class DependentObject2 implements Dependent {
  String? a1;
  String? a2;
  String? a3;
  String? a4;
  String? a5;
  String? a6;
  String? a7;
  String? a8;
  String? a9;
  String? a10;
  required String b;
  String? id;
  IgataOmittable<Object?> c;
}

/// Pattern: `^[0-9]{3}`
typedef Leading = String;

/// Pattern: `[0-9]{3}$`
typedef Trailing = String;

/// A reference that adds only a pattern adds nothing: the first reference stays.
typedef BothEnds = Leading;

class Card {
  String get kind => 'card';
  required String number;
}

class Bank {
  String get kind => 'bank';
  required String iban;
}

class Wallet {
  String get kind => 'wallet';
  required String address;
}

class Cash {
  String get kind => 'cash';
  required String currency;
}

class Check {
  String get kind => 'check';
  required String routing;
}

class Credit {
  String get kind => 'credit';
  required int limit;
}

/// Each member of the oneOf is a variant, closed by unevaluatedProperties.
sealed class Payment { // oneOf
  PaymentObject1,
  PaymentObject2,
  PaymentObject3,
  PaymentObject4,
  PaymentObject5,
  PaymentObject6,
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

class PaymentObject3 implements Payment {
  String get kind => 'wallet';
  required String address;
  closed;
}

class PaymentObject4 implements Payment {
  String get kind => 'cash';
  required String currency;
  closed;
}

class PaymentObject5 implements Payment {
  String get kind => 'check';
  required String routing;
  closed;
}

class PaymentObject6 implements Payment {
  String get kind => 'credit';
  required int limit;
  closed;
}
