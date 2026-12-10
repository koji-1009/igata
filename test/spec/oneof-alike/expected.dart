/// Both members require id alone: the second is decoded only where the first is not, with a warning.
sealed class Alike { // oneOf
  AlikeObject1,
  AlikeObject2,
}

class AlikeObject1 implements Alike {
  required String id;
}

class AlikeObject2 implements Alike {
  required int id;
}

/// Members that require other keys are told apart: no warning.
sealed class ByRequired { // oneOf
  ByRequiredObject1,
  ByRequiredObject2,
}

class ByRequiredObject1 implements ByRequired {
  required String a;
}

class ByRequiredObject2 implements ByRequired {
  required String b;
}

/// Nor members that fix a key to other values.
sealed class ByValue { // oneOf
  ByValueObject1,
  ByValueObject2,
}

class ByValueObject1 implements ByValue {
  String get kind => 'a';
}

class ByValueObject2 implements ByValue {
  String get kind => 'b';
}

/// Nor closed members that admit other keys.
sealed class ByKeys { // oneOf
  ByKeysObject1,
  ByKeysObject2,
}

class ByKeysObject1 implements ByKeys {
  String? a;
  closed;
}

class ByKeysObject2 implements ByKeys {
  String? b;
  closed;
}

class Cat implements ByDiscriminator {
  String? name;
}

class Dog implements ByDiscriminator {
  int? name;
}

/// Nor members the discriminator's values tell apart.
sealed class ByDiscriminator { // oneOf, discriminator 'kind'
  Cat = 'Cat',
  Dog = 'Dog',
}

/// anyOf decodes the first member that matches: no warning.
sealed class AnyAlike { // anyOf
  AnyAlikeObject1,
  AnyAlikeObject2,
}

class AnyAlikeObject1 implements AnyAlike {
  required String id;
}

class AnyAlikeObject2 implements AnyAlike {
  required int id;
}

/// The third is decoded only where neither before it is: a warning for each.
sealed class Thrice { // oneOf
  ThriceObject1,
  ThriceObject2,
  ThriceObject3,
}

class ThriceObject1 implements Thrice {
  String? a;
}

class ThriceObject2 implements Thrice {
  int? a;
}

class ThriceObject3 implements Thrice {
  bool? a;
}
