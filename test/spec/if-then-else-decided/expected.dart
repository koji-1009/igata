/// What the schema admits decides its if: none of its values passes, so then asks nothing, with no warning.
class NeverPasses {
  String get kind => 'c';
  String? x;
}

/// And else holds for every value.
class ElseHolds {
  String get kind => 'c';
  required String y;
}

/// Every value passes its if: then holds.
class AlwaysPasses {
  bool get flag => true;
  required String x;
}

/// An allOf member's allOf member's if is read in the whole schema.
class Nested {
  required NestedKind kind;
  String? x;
}

enum NestedKind {
  a('a'),
  b('b'),
}

/// Strings pass an if of object keywords: what the objects admit does not decide it.
sealed class OtherKinds { // oneOf
  OtherKindsObject1,
  OtherKindsString(String),
}

class OtherKindsObject1 implements OtherKinds {
  String get kind => 'c';
}

/// then and else that bound lengths and numbers alone add nothing a Dart type says, with no warning.
class Bounds {
  required StringOrNum v;
}

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// Where then leaves out a value the schema lists, the parts differ in v alone: v is bb, which then leaves of the strings, or 1, with no warning.
class BoundsDropValues {
  required BoundsDropValuesV v;
}

enum BoundsDropValuesV {
  bb('bb'),
  $1(1),
}
