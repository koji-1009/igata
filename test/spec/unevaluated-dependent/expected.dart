class Base {
  String? x;
  String? y;
}

sealed class DependentDiamond { // anyOf
  DependentDiamondObject1,
  DependentDiamondObject2,
}

class DependentDiamondObject1 implements DependentDiamond {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

sealed class DependentDiamondObject2 implements DependentDiamond { // oneOf
  DependentDiamondObject2Object1,
  DependentDiamondObject2Object2,
}

class DependentDiamondObject2Object1 implements DependentDiamondObject2 {
  String? a;
  required String x;
  absent 'y';
}

class DependentDiamondObject2Object2 implements DependentDiamondObject2 {
  String? a;
  required String y;
  absent 'x';
}

sealed class DependentNested { // anyOf
  DependentNestedObject1,
  DependentNestedObject2,
}

class DependentNestedObject1 implements DependentNested {
  String? b;
  absent 'a';
}

sealed class DependentNestedObject2 implements DependentNested { // anyOf
  DependentNestedObject2Object1,
  DependentNestedObject2Object2,
}

class DependentNestedObject2Object1 implements DependentNestedObject2 {
  String? a;
  absent 'b';
}

class DependentNestedObject2Object2 implements DependentNestedObject2 {
  String? a;
  String? b;
  String? c;
}

class DependentOpen {
  String? a;
  Map<String, Object?> additionalProperties;
}

typedef Anything = Object?;

class DependentAnything {
  String? a;
  closed;
}

class MemberAnything {
  String? a;
  closed;
}

/// A key then, else or a dependent schema requires and none declares is not evaluated: no object has it.
typedef Undeclared = Never;
