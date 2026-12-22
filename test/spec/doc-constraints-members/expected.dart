class Tag {
  String? label;
  /// Min length: `1`
  /// Max length: `10`
  /// Pattern: `^[A-Z]`
  String? code;
  /// Unique items
  List<String>? aliases;
  /// Minimum: `1`
  int? size;
  /// Max length: `7`
  String? color;
  closed;
}

class Rest {
  String? id;
  String? note;
  Map<String, String> additionalProperties;
}

sealed class Mark { // anyOf
  MarkObject1,
  MarkString(String),
}

/// Max properties: `5`
class MarkObject1 implements Mark {
  /// Max length: `20`
  String? label;
}

sealed class Pair { // anyOf
  PairList1,
  PairString(String),
}

/// Min items: `2`
class PairList1(String item1, int item2) implements Pair;

/// Min properties: `1`
class Entry {
  String? a;
  /// Max length: `3`
  IgataOmittable<Object?> id;
}

/// Min properties: `1`
typedef EntryInput = Entry;

class Login {
  String? a;
  /// Max length: `6`
  IgataOmittable<Object?> pin;
}

typedef LoginInput = Login;

class Labels {
  String? id;
  /// Max length: `8`
  String? note;
  Map<String, String> additionalProperties;
}

sealed class Parcel { // anyOf
  ParcelObject1,
  ParcelObject3,
}

class ParcelObject1 implements Parcel {
  String? code;
  IgataOmittable<Object?> id;
}

class ParcelObject3 implements Parcel {
  String? code;
  String? at;
}

typedef ParcelInput = ParcelObject1;

class Stop {
  StopPlace? place;
}

class StopPlace {
  String? code;
}

sealed class Leg { // anyOf
  LegList1,
  LegList2,
}

/// Min items: `1`
class LegList1(LegList1Item1 item1) implements Leg;

class LegList1Item1 {
  LegList1Item1Place? place;
}

class LegList1Item1Place {
  String? code;
  String? zone;
}

/// Min items: `1`
class LegList2(LegList2Item1 item1) implements Leg;

class LegList2Item1 {
  LegList2Item1Place? place;
  String? at;
}

class LegList2Item1Place {
  String? code;
  String? zone;
}

typedef LegInput = LegList1;

class Route(RouteItem1 item1, List<RouteItem2Item> item2, RouteItem3 item3, Person item4);

class RouteItem1 {
  String? name;
  Map<String, RouteItem1Value> additionalProperties;
}

class RouteItem1Value {
  int? n;
}

class RouteItem2Item {
  /// Max length: `8`
  String? x;
}

sealed class RouteItem3 { // oneOf
  RouteItem3String(String),
  RouteItem3Object2,
}

class RouteItem3Object2 implements RouteItem3 {
  String? y;
}

class Person {
  /// Min length: `1`
  String? name;
}

typedef Owner = Person;
