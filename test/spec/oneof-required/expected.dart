typedef Anything = Object?;

sealed class Targets { // oneOf
  TargetsObject1,
  TargetsObject2,
  TargetsObject3,
}

class TargetsObject1 implements Targets {
  required List<String> repositories;
  absent 'lists';
  absent 'owners';
}

class TargetsObject2 implements Targets {
  required List<String> lists;
  absent 'repositories';
  absent 'owners';
}

class TargetsObject3 implements Targets {
  required List<String> owners;
  absent 'repositories';
  absent 'lists';
}

sealed class Forms { // oneOf
  FormsObject1,
  FormsObject2,
  FormsObject3,
}

/// by a
class FormsObject1 implements Forms {
  required Object? a;
  absent 'b';
  absent 'c';
}

class FormsObject2 implements Forms {
  required Object? b;
  /// any
  IgataOmittable<Anything> d;
  absent 'c';
  absent 'a';
}

/// by c
class FormsObject3 implements Forms {
  required Object? c;
  absent 'a';
  absent 'b';
}

sealed class ByC { // oneOf, or null
  ByCObject1,
  ByCList(List<Object?>),
  ByCString(String),
  ByCNum(num),
  ByCBool(bool),
}

class ByCObject1 implements ByC {
  required Object? c;
}

sealed class Pair { // oneOf
  PairObject1,
  PairObject2,
}

class PairObject1 implements Pair {
  required Object? a;
  required Object? b;
  absent 'c';
}

class PairObject2 implements Pair {
  required Object? c;
}

sealed class Mixed { // oneOf
  MixedObject1,
  MixedObject2,
  MixedObject3,
  MixedObject4,
  MixedObject5,
  MixedObject6,
}

class MixedObject1 implements Mixed {
  required Object? a;
  absent 'c';
  absent 'e';
}

class MixedObject2 implements Mixed {
  required Object? c;
  absent 'a';
  absent 'e';
  absent 'h';
}

class MixedObject3 implements Mixed {
  required num b;
}

class MixedObject4 implements Mixed {
  /// Min length: `1`
  required Object? d;
}

class MixedObject5 implements Mixed {
  required Object? g;
  absent 'f';
}

class MixedObject6 implements Mixed {
  required Object? e;
  absent 'a';
  absent 'c';
}

/// Keywords next to a $ref apply too: it requires its target's keys and its own.
sealed class RefRequired { // oneOf
  RefRequiredObject1,
  RefRequiredObject2,
}

class RefRequiredObject1 implements RefRequired {
  required Object? h;
  required Object? c;
  absent 'a';
}

class RefRequiredObject2 implements RefRequired {
  required Object? a;
}

/// So do the members of an allOf, all of which ask keys alone.
sealed class AllOfRequired { // oneOf
  AllOfRequiredObject1,
  AllOfRequiredObject2,
}

class AllOfRequiredObject1 implements AllOfRequired {
  required Object? c;
  required Object? h;
  absent 'a';
}

class AllOfRequiredObject2 implements AllOfRequired {
  required Object? c;
  required Object? a;
  absent 'h';
}

/// A key the target requires already leaves the objects without the other member's.
class TargetRequires {
  required String k;
  absent 'id';
}

/// Where a third admits every value of both, it is the type.
class ThirdAdmits {
  required Object? k;
}

/// A key the target requires, asked again beside another, leaves the other to tell them apart.
sealed class AskedAgain { // oneOf
  AskedAgainObject1,
  AskedAgainObject2,
}

class AskedAgainObject1 implements AskedAgain {
  required String k;
  required String id;
  absent 'z';
}

class AskedAgainObject2 implements AskedAgain {
  required String k;
  required Object? z;
  absent 'id';
}

/// So where each member of a union requires the key: the third admits the first's values, so the second's have no id.
sealed class UnionRequires { // oneOf
  UnionRequiresObject2,
  UnionRequiresObject3,
}

sealed class UnionRequiresObject2 implements UnionRequires { // oneOf
  UnionRequiresObject2Object1,
  UnionRequiresObject2Object2,
}

class UnionRequiresObject2Object1 implements UnionRequiresObject2 {
  String get kind => 'circle';
  num? r;
  required Object? side;
  absent 'id';
}

class UnionRequiresObject2Object2 implements UnionRequiresObject2 {
  String get kind => 'square';
  required num side;
  absent 'id';
}

class UnionRequiresObject3 implements UnionRequires {
  required Object? id;
}

sealed class Shape { // oneOf
  ShapeObject1,
  ShapeObject2,
}

class ShapeObject1 implements Shape {
  String get kind => 'circle';
  num? r;
}

class ShapeObject2 implements Shape {
  String get kind => 'square';
  num? side;
}

class Keyed {
  required String k;
  String? id;
}

class Alone {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// Annotations beside required ask nothing more.
sealed class AnnotatedKeys { // oneOf
  AnnotatedKeysObject1,
  AnnotatedKeysObject2,
}

/// Default: `{"a": 1}`
class AnnotatedKeysObject1 implements AnnotatedKeys {
  required Object? a;
  absent 'b';
}

class AnnotatedKeysObject2 implements AnnotatedKeys {
  required Object? b;
  absent 'a';
}

/// Annotations alone admit every value, so what the other member admits is in two: required admits every value but the objects without a, which are left.
class Annotated {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// type: object requires no key either: an object with a matches both.
sealed class AnyObject { // oneOf, or null
  AnyObjectObject1,
  AnyObjectList(List<Object?>),
  AnyObjectString(String),
  AnyObjectNum(num),
  AnyObjectBool(bool),
}

class AnyObjectObject1 implements AnyObject {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// Nor do properties that admit any value.
class Declared {
  IgataOmittable<Object?> a;
  absent 'b';
}

/// A member property that restates the declaration of the property beside the oneOf, apart from annotations, asks nothing more.
sealed class Restated { // oneOf
  RestatedObject1,
  RestatedObject2,
}

class RestatedObject1 implements Restated {
  required String a;
  absent 'b';
}

class RestatedObject2 implements Restated {
  required String b;
  absent 'a';
}

sealed class RestatedType { // oneOf
  RestatedTypeObject1,
  RestatedTypeObject2,
}

class RestatedTypeObject1 implements RestatedType {
  required String a;
  absent 'b';
}

class RestatedTypeObject2 implements RestatedType {
  required String b;
  absent 'a';
}

/// One that asks more is not counted: an object with a and b may match both.
sealed class Narrower { // oneOf
  NarrowerObject1,
  NarrowerObject2,
}

class NarrowerObject1 implements Narrower {
  /// Min length: `1`
  required String a;
  String? b;
}

class NarrowerObject2 implements Narrower {
  String? a;
  required String b;
}

/// Nor is one that leaves out keywords of the declaration: without properties, additionalProperties: false rejects x.
sealed class Fewer { // oneOf
  FewerObject1,
  FewerObject2,
}

class FewerObject1 implements Fewer {
  required Map<String, Never> a;
  String? b;
}

class FewerObject2 implements Fewer {
  FewerObject2A? a;
  required String b;
}

class FewerObject2A {
  IgataOmittable<Object?> x;
  closed;
}

/// A member that has all of another's keys admits nothing; the one left is the type, without null, which both admit.
class Superset {
  required String a;
  absent 'b';
}

sealed class Either { // anyOf, or null
  EitherObject1,
  EitherList(List<Object?>),
  EitherString(String),
  EitherNum(num),
  EitherBool(bool),
  EitherObject2,
}

class EitherObject1 implements Either {
  required Object? a;
}

class EitherObject2 implements Either {
  required Object? b;
}

sealed class Run { // oneOf
  RunObject1,
  RunObject2,
}

class RunObject1 implements Run {
  String get status => 'completed';
  required String conclusion;
}

class RunObject2 implements Run {
  String get status => 'queued';
  String? conclusion;
}

sealed class PatternUpdate { // anyOf, or null
  PatternUpdateObject1,
  PatternUpdateList(List<Object?>),
  PatternUpdateString(String),
  PatternUpdateNum(num),
  PatternUpdateBool(bool),
  PatternUpdateObject2,
}

class PatternUpdateObject1 implements PatternUpdate {
  required String pattern;
  String? delimiter;
  required int version;
}

class PatternUpdateObject2 implements PatternUpdate {
  String? pattern;
  required String delimiter;
  required int version;
}
