/// Without type, each if is read in the objects, as with type: object.
sealed class Parcel { // oneOf, or null
  ParcelObject1,
  ParcelList(List<Object?>),
  ParcelString(String),
  ParcelNum(num),
  ParcelBool(bool),
}

sealed class ParcelObject1 implements Parcel { // oneOf
  ParcelObject1Object1,
  ParcelObject1Object2,
}

sealed class ParcelObject1Object1 implements ParcelObject1 { // oneOf
  ParcelObject1Object1Object1,
  ParcelObject1Object1Object2,
}

class ParcelObject1Object1Object1 implements ParcelObject1Object1 {
  String get kind => 'a';
  String get size => 's';
  required String x;
  required String y;
}

class ParcelObject1Object1Object2 implements ParcelObject1Object1 {
  String get kind => 'b';
  String get size => 's';
  required String y;
}

sealed class ParcelObject1Object2 implements ParcelObject1 { // oneOf
  ParcelObject1Object2Object1,
  ParcelObject1Object2Object2,
}

class ParcelObject1Object2Object1 implements ParcelObject1Object2 {
  String get kind => 'a';
  String get size => 'l';
  required String x;
}

class ParcelObject1Object2Object2 implements ParcelObject1Object2 {
  String get kind => 'b';
  String get size => 'l';
}

/// So it is in the member of a union that has the objects.
sealed class Event { // oneOf
  EventFull,
  EventString(String),
}

/// Full
sealed class EventFull implements Event { // oneOf
  EventFullObject1,
  EventFullObject2,
}

class EventFullObject1 implements EventFull {
  required String id;
  required String end;
  required String reason;
}

class EventFullObject2 implements EventFull {
  required String id;
  absent 'end';
}

/// Not where two members have objects.
sealed class Mixed { // anyOf
  MixedFull,
  MixedNamed,
  MixedString(String),
}

/// Full
class MixedFull implements Mixed {
  required String id;
  String? end;
  IgataOmittable<Object?> reason;
}

/// Named
class MixedNamed implements Mixed {
  required String name;
  IgataOmittable<Object?> end;
  IgataOmittable<Object?> reason;
}

class Range implements RangeOrId {
  required String id;
  String? end;
}

sealed class RangeOrId { // oneOf
  Range,
  RangeOrIdString(String),
}

/// One that says only what no Dart type says leaves the target's type.
typedef Ended = RangeOrId;

/// Its else is read for every value, as with type: object.
sealed class Choice { // oneOf, or null
  ChoiceObject1,
  ChoiceList(List<Object?>),
  ChoiceString(String),
  ChoiceNum(num),
  ChoiceBool(bool),
}

sealed class ChoiceObject1 implements Choice { // anyOf
  ChoiceObject1Object1,
  ChoiceObject1Object2,
}

class ChoiceObject1Object1 implements ChoiceObject1 {
  ChoiceObject1Object1K? k;
  required String c;
}

enum ChoiceObject1Object1K {
  a('a'),
}

class ChoiceObject1Object2 implements ChoiceObject1 {
  String? k;
  required String d;
}

/// A member of several kinds is read in each.
sealed class Kinds { // oneOf
  KindsObject1,
  KindsList(List<Object?>),
  KindsString(String),
}

sealed class KindsObject1 implements Kinds { // oneOf
  KindsObject1Object1,
  KindsObject1Object2,
}

class KindsObject1Object1 implements KindsObject1 {
  required String id;
  required String end;
  required String reason;
}

class KindsObject1Object2 implements KindsObject1 {
  required String id;
  absent 'end';
}

/// unevaluatedProperties closes the class of each case.
sealed class Closed { // oneOf
  ClosedObject1,
  ClosedString(String),
}

sealed class ClosedObject1 implements Closed { // oneOf
  ClosedObject1Object1,
  ClosedObject1Object2,
}

class ClosedObject1Object1 implements ClosedObject1 {
  required String id;
  required String end;
  required String reason;
  closed;
}

class ClosedObject1Object2 implements ClosedObject1 {
  required String id;
  absent 'end';
  closed;
}

/// Also where else is read for every value.
sealed class Way { // oneOf, or null
  WayObject1,
  WayList(List<Object?>),
  WayString(String),
  WayNum(num),
  WayBool(bool),
}

sealed class WayObject1 implements Way { // anyOf
  WayObject1Object1,
  WayObject1Object2,
}

class WayObject1Object1 implements WayObject1 {
  String get k => 'a';
  String? c;
  closed;
}

class WayObject1Object2 implements WayObject1 {
  String? k;
  String? d;
  closed;
}
