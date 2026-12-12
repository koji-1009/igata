/// maxProperties in an open object says how many of its properties at most are present: other keys count too.
///
/// Max properties: `1`
class OnlyA {
  required String a;
  absent 'b';
  closed;
}

/// Without required, one of its properties or none may be there: a class without b, and one without a.
///
/// Max properties: `1`
sealed class AtMostOne { // anyOf
  AtMostOneObject1,
  AtMostOneObject2,
}

class AtMostOneObject1 implements AtMostOne {
  String? a;
  absent 'b';
}

class AtMostOneObject2 implements AtMostOne {
  String? b;
  absent 'a';
}

/// Beside a required one, as many more as maxProperties leaves room for: a class for each, the others absent.
///
/// Max properties: `2`
sealed class RoomForOne { // anyOf
  RoomForOneObject1,
  RoomForOneObject2,
}

class RoomForOneObject1 implements RoomForOne {
  required String a;
  String? b;
  absent 'c';
}

class RoomForOneObject2 implements RoomForOne {
  required String a;
  String? c;
  absent 'b';
}

/// More required than that admits no object.
typedef TooManyRequired = Never;

/// minProperties says nothing of them: other keys may make the count.
///
/// Min properties: `2`
class NoFewest {
  String? a;
  String? b;
}
