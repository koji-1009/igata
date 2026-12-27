class RO {
  String? x;
}

class Holder {
  /// Wrapped to add a description.
  RO? owner;
  String? note;
}

class HolderInput {
  String? note;
}

/// required next to allOf does not bring back a readOnly property when sending.
class Derived {
  required String id;
  required String name;
}

/// required next to allOf does not bring back a readOnly property when sending.
class DerivedInput {
  required String name;
}

class Stamped {
  String? stamp;
}

typedef StampedInput = Map<String, Object?>;

/// Every allOf member counts, a $ref after an inline schema too.
class Mixed {
  required String name;
  required String stamp;
}

/// Every allOf member counts, a $ref after an inline schema too.
class MixedInput {
  required String name;
}

typedef StampedBase = Stamped;

typedef StampedBaseInput = StampedInput;

/// required in another member does not bring back what a referenced member leaves out, through its own allOf too.
class RequiredInMember {
  required String stamp;
}

/// required in another member does not bring back what a referenced member leaves out, through its own allOf too.
typedef RequiredInMemberInput = StampedBaseInput;

/// Nor required in a member's allOf.
class RequiredInNestedMember {
  required String stamp;
}

/// Nor required in a member's allOf.
typedef RequiredInNestedMemberInput = StampedBaseInput;

class Circle implements Shape {
  String get kind => 'circle';
  required num radius;
}

class CircleInput implements ShapeInput {
  required num radius;
}

class Square implements Shape {
  String get kind => 'square';
  required num side;
}

class SquareInput implements ShapeInput {
  required num side;
}

sealed class Shape { // oneOf
  Circle,
  Square,
}

sealed class ShapeInput { // oneOf
  CircleInput,
  SquareInput,
}

class Stored implements Either {
  String? id;
  String? name;
  required String region;
}

class StoredInput implements EitherInput {
  String? name;
  required String region;
}

class Imported implements Either, EitherInput {
  String? id;
  String? name;
  required String source;
}

/// An id is left out when sending where it is readOnly only.
sealed class Item { // anyOf
  ItemObject1,
  ItemObject2,
  ItemObject3,
  ItemObject4,
}

class ItemObject1 implements Item {
  required String id;
  required String region;
  absent 'name';
}

class ItemObject2 implements Item {
  required String id;
  required String source;
  absent 'name';
}

class ItemObject3 implements Item {
  required String name;
  required String region;
  absent 'id';
}

class ItemObject4 implements Item {
  required String name;
  required String source;
  absent 'id';
}

/// An id is left out when sending where it is readOnly only.
sealed class ItemInput { // anyOf
  ItemInputObject1,
  ItemInputObject2,
  ItemInputObject3,
}

class ItemInputObject1 implements ItemInput {
  required String region;
  absent 'name';
}

class ItemInputObject2 implements ItemInput {
  required String id;
  required String source;
  absent 'name';
}

class ItemInputObject3 implements ItemInput {
  required String name;
  required String source;
  absent 'id';
}

sealed class Either { // oneOf
  Stored,
  Imported,
}

sealed class EitherInput { // oneOf
  StoredInput,
  Imported,
}

/// So where a member is a union.
sealed class Nested { // anyOf
  NestedObject1,
  NestedObject2,
}

sealed class NestedObject1 implements Nested { // oneOf
  NestedObject1Object1,
  NestedObject1Object2,
}

class NestedObject1Object1 implements NestedObject1 {
  required String id;
  required String region;
  absent 'name';
}

class NestedObject1Object2 implements NestedObject1 {
  required String id;
  required String source;
  absent 'name';
}

sealed class NestedObject2 implements Nested { // oneOf
  NestedObject2Object1,
  NestedObject2Object2,
}

class NestedObject2Object1 implements NestedObject2 {
  required String name;
  required String region;
  absent 'id';
}

class NestedObject2Object2 implements NestedObject2 {
  required String name;
  required String source;
  absent 'id';
}

/// So where a member is a union.
sealed class NestedInput { // anyOf
  NestedInputObject1,
  NestedInputObject2,
}

sealed class NestedInputObject1 implements NestedInput { // oneOf
  NestedInputObject1Object1,
  NestedInputObject1Object2,
}

class NestedInputObject1Object1 implements NestedInputObject1 {
  required String region;
  absent 'name';
}

class NestedInputObject1Object2 implements NestedInputObject1 {
  required String id;
  required String source;
  absent 'name';
}

class NestedInputObject2 implements NestedInput {
  required String name;
  required String source;
  absent 'id';
}

/// Only a square that is received has a kind, which no circle's is.
typedef Round = Circle;

/// Only a square that is received has a kind, which no circle's is.
typedef RoundInput = ShapeInput;
