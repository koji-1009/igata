sealed class Either { // oneOf
  EitherObject1,
  EitherObject2,
}

sealed class EitherObject1 implements Either { // oneOf
  EitherObject1Object1,
  EitherObject1Object2,
}

class EitherObject1Object1 implements EitherObject1 {
  required String a;
  required String c;
}

class EitherObject1Object2 implements EitherObject1 {
  required int b;
  required String c;
  required Object? a;
}

class EitherObject2 implements Either {
  required int b;
  absent 'a';
}

/// Every string is of two members of the oneOf, so of none, whatever then asks of it: each value is as else asks.
///
/// Min properties: `2`
sealed class RangeOrCount { // oneOf
  RangeOrCountObject1,
  RangeOrCountObject2,
}

class RangeOrCountObject1 implements RangeOrCount {
  required String start;
}

class RangeOrCountObject2 implements RangeOrCount {
  required int count;
}

/// So where the if is an allOf member's.
sealed class CountOrRange { // oneOf
  CountOrRangeObject1,
  CountOrRangeObject2,
}

class CountOrRangeObject1 implements CountOrRange {
  required int count;
}

class CountOrRangeObject2 implements CountOrRange {
  required String start;
}

/// So beside an anyOf: it is an object with c.
sealed class BesideAnyOf { // anyOf
  BesideAnyOfObject1,
  BesideAnyOfObject2,
}

class BesideAnyOfObject1 implements BesideAnyOf {
  required String a;
  required Object? c;
}

class BesideAnyOfObject2 implements BesideAnyOf {
  required int b;
  required Object? c;
}
