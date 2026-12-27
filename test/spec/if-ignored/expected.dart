typedef IfList = List<String>;

sealed class NotKindTyped { // anyOf
  NotKindTypedObject1,
  NotKindTypedObject2,
}

class NotKindTypedObject1 implements NotKindTyped {
  String? kind;
  required int n;
}

class NotKindTypedObject2 implements NotKindTyped {
  String get kind => 'x';
  int? n;
}

typedef BoundsBoth = List<Object?>;

sealed class IfNotProps { // oneOf
  IfNotPropsObject1,
  IfNotPropsObject2,
}

class IfNotPropsObject1 implements IfNotProps {
  String get kind => 'b';
  required String v;
}

class IfNotPropsObject2 implements IfNotProps {
  IfNotPropsObject2Kind? kind;
  String? v;
}

enum IfNotPropsObject2Kind {
  a('a'),
}

sealed class IfOneOfKinds { // oneOf
  IfOneOfKindsObject1,
  IfOneOfKindsObject2,
}

sealed class IfOneOfKindsObject1 implements IfOneOfKinds { // oneOf
  IfOneOfKindsObject1Object1,
  IfOneOfKindsObject1Object2,
}

class IfOneOfKindsObject1Object1 implements IfOneOfKindsObject1 {
  String get kind => 'a';
  /// Max length: `3`
  String? x;
}

class IfOneOfKindsObject1Object2 implements IfOneOfKindsObject1 {
  String get kind => 'b';
  /// Max length: `3`
  String? x;
}

class IfOneOfKindsObject2 implements IfOneOfKinds {
  IfOneOfKindsObject2Kind? kind;
  String? x;
}

enum IfOneOfKindsObject2Kind {
  c('c'),
}

sealed class IfAnyOfRequired { // oneOf
  IfAnyOfRequiredObject1,
  IfAnyOfRequiredObject2,
}

sealed class IfAnyOfRequiredObject1 implements IfAnyOfRequired { // anyOf
  IfAnyOfRequiredObject1Object1,
  IfAnyOfRequiredObject1Object2,
}

class IfAnyOfRequiredObject1Object1 implements IfAnyOfRequiredObject1 {
  required String a;
  String? b;
  /// Max length: `3`
  String? c;
}

class IfAnyOfRequiredObject1Object2 implements IfAnyOfRequiredObject1 {
  String? a;
  required String b;
  /// Max length: `3`
  String? c;
}

class IfAnyOfRequiredObject2 implements IfAnyOfRequired {
  String? c;
  absent 'a';
  absent 'b';
}

sealed class PassedNot { // anyOf
  PassedNotObject1,
  PassedNotObject2,
}

class PassedNotObject1 implements PassedNot {
  String get a => 'x';
  String? b;
}

class PassedNotObject2 implements PassedNot {
  String? a;
  int? b;
}

typedef ItemsTwice = List<String>;

enum IfOneOfTwice {
  a('a'),
  b('b'),
}

enum IfObjects {
  value1(<String, Object?>{'a': 1}),
  value2(<String, Object?>{'a': 'x'}),
}

enum IfNested {
  value1(<String, Object?>{'a': 1}),
}

typedef IfNotListed = List<int>;
