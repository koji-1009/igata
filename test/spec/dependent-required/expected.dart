/// Without a, or with b.
sealed class Pair { // anyOf
  PairObject1,
  PairObject2,
}

class PairObject1 implements Pair {
  String? b;
  absent 'a';
}

class PairObject2 implements Pair {
  String? a;
  required String b;
}

/// Each key's classes meet the next's; a class another admits every object of is left out: a class without a and c, and one with b.
sealed class Two { // anyOf
  TwoObject1,
  TwoObject2,
}

class TwoObject1 implements Two {
  String? b;
  absent 'a';
  absent 'c';
}

class TwoObject2 implements Two {
  String? a;
  required String b;
  String? c;
}

/// A class that requires a key it leaves out is none.
sealed class Chained { // anyOf
  ChainedObject1,
  ChainedObject2,
  ChainedObject3,
}

class ChainedObject1 implements Chained {
  String? c;
  absent 'a';
  absent 'b';
}

class ChainedObject2 implements Chained {
  String? b;
  required String c;
  absent 'a';
}

class ChainedObject3 implements Chained {
  String? a;
  required String b;
  required String c;
}

/// A required key requires its keys.
class Required {
  required String a;
  required String b;
}

/// A key whose keys every object has asks nothing.
class Met {
  String? a;
  required String b;
}

/// Nor does a list without keys, or what is no list.
typedef Nothing = Map<String, Object?>;

/// A key that requires a key no object has is not there, nor is a key that requires it.
class ClosedChain {
  String? e;
  absent 'a';
  absent 'b';
  closed;
}

/// Where that key is required, there is no object.
typedef ClosedRequired = Never;

/// A key it requires that no property declares is any value.
sealed class Undeclared { // anyOf
  UndeclaredObject1,
  UndeclaredObject2,
}

class UndeclaredObject1 implements Undeclared {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class UndeclaredObject2 implements Undeclared {
  String? a;
  required Object? b;
}

/// null passes dependentRequired, which asks only of objects.
sealed class OrNull { // anyOf, or null
  OrNullObject1,
  OrNullObject2,
}

class OrNullObject1 implements OrNull {
  String? b;
  absent 'a';
}

class OrNullObject2 implements OrNull {
  String? a;
  required String b;
}

/// Strings, which type names too, pass it: a class without a, one with b, or a String.
sealed class OrString { // oneOf
  OrStringObject1,
  OrStringString(String),
}

sealed class OrStringObject1 implements OrString { // anyOf
  OrStringObject1Object1,
  OrStringObject1Object2,
}

class OrStringObject1Object1 implements OrStringObject1 {
  String? b;
  absent 'a';
}

class OrStringObject1Object2 implements OrStringObject1 {
  String? a;
  required String b;
}

/// Without type, every value of another kind passes it.
sealed class Typeless { // oneOf, or null
  TypelessObject1,
  TypelessList(List<Object?>),
  TypelessString(String),
  TypelessNum(num),
  TypelessBool(bool),
}

sealed class TypelessObject1 implements Typeless { // anyOf
  TypelessObject1Object1,
  TypelessObject1Object2,
}

class TypelessObject1Object1 implements TypelessObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class TypelessObject1Object2 implements TypelessObject1 {
  required Object? b;
}

/// A member's, of every kind, is of the kinds the schema says.
sealed class InMember { // anyOf, or null
  InMemberObject1,
  InMemberObject2,
}

class InMemberObject1 implements InMember {
  String? b;
  absent 'a';
}

class InMemberObject2 implements InMember {
  String? a;
  required String b;
}

/// A member's objects and strings are a variant each, as those of any member of several kinds.
sealed class OfMember { // oneOf
  OfMemberObject1,
  OfMemberString(String),
  OfMemberInt(int),
}

sealed class OfMemberObject1 implements OfMember { // anyOf
  OfMemberObject1Object1,
  OfMemberObject1Object2,
}

class OfMemberObject1Object1 implements OfMemberObject1 {
  String? b;
  absent 'a';
}

class OfMemberObject1Object2 implements OfMemberObject1 {
  String? a;
  required String b;
}

/// So they are where a schema of the member's allOf says it.
sealed class OfAllOf { // oneOf
  OfAllOfObject1,
  OfAllOfString(String),
  OfAllOfInt(int),
}

sealed class OfAllOfObject1 implements OfAllOf { // anyOf
  OfAllOfObject1Object1,
  OfAllOfObject1Object2,
}

class OfAllOfObject1Object1 implements OfAllOfObject1 {
  String? b;
  absent 'a';
}

class OfAllOfObject1Object2 implements OfAllOfObject1 {
  String? a;
  required String b;
}

/// And where the member and the schema it refers to ask of two keys.
sealed class OfRef { // oneOf
  OfRefObject1,
  OfRefString(String),
  OfRefInt(int),
}

sealed class OfRefObject1 implements OfRef { // anyOf
  OfRefObject1Object1,
  OfRefObject1Object2,
}

sealed class OfRefObject1Object1 implements OfRefObject1 { // anyOf
  OfRefObject1Object1Object1,
  OfRefObject1Object1Object2,
}

class OfRefObject1Object1Object1 implements OfRefObject1Object1 {
  String? b;
  absent 'a';
  absent 'c';
}

class OfRefObject1Object1Object2 implements OfRefObject1Object1 {
  String? a;
  required String b;
  absent 'c';
}

sealed class OfRefObject1Object2 implements OfRefObject1 { // anyOf
  OfRefObject1Object2Object1,
  OfRefObject1Object2Object2,
}

class OfRefObject1Object2Object1 implements OfRefObject1Object2 {
  String? b;
  required Object? d;
  absent 'a';
}

class OfRefObject1Object2Object2 implements OfRefObject1Object2 {
  String? a;
  required String b;
  required Object? d;
}
