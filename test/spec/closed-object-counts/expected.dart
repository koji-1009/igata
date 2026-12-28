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

/// A minProperties the required properties already meet asks nothing more: the classes are those of maxProperties.
///
/// Min properties: `1`
/// Max properties: `2`
sealed class RequiredBetween { // anyOf
  RequiredBetweenObject1,
  RequiredBetweenObject2,
}

class RequiredBetweenObject1 implements RequiredBetween {
  required String a;
  String? b;
  absent 'c';
  closed;
}

class RequiredBetweenObject2 implements RequiredBetween {
  required String a;
  String? c;
  absent 'b';
  closed;
}

/// A maxProperties as many as the properties asks nothing; minProperties 1 of two is a class requiring each.
///
/// Min properties: `1`
/// Max properties: `2`
sealed class AtLeastOne { // anyOf
  AtLeastOneObject1,
  AtLeastOneObject2,
}

class AtLeastOneObject1 implements AtLeastOne {
  required String a;
  String? b;
  closed;
}

class AtLeastOneObject2 implements AtLeastOne {
  String? a;
  required String b;
  closed;
}

/// minProperties above maxProperties admits nothing.
typedef Contradictory = Never;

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

typedef NamesTooFew = Never;

typedef TooFewOrText = String;

typedef TooFewEither = Never;
