/// Reaches into Inn and holds it: it is left out beside a member that admits its every value, also of unions met.
class Stay {
  String? at;
  Inn? inn;
}

class Inn {
  String? name;
  InnLast? last;
}

sealed class InnLast { // anyOf
  InnLastObject2,
  InnLastString(String),
}

class InnLastObject2 implements InnLast {
  IgataOmittable<Object?> at;
  IgataOmittable<Object?> inn;
}

/// Reaches into Shop, whose unions have it as a member: they are as where Shop is first.
class Order {
  required String buyer;
  ShopAddress? to;
  /// Min length: `3`
  String? code;
  Tags? tags;
}

class Shop {
  String? name;
  ShopAddress? address;
  ShopRecent? recent;
  Order? last;
}

class ShopAddress {
  String? city;
}

sealed class ShopRecent { // anyOf
  ShopRecentObject2,
  ShopRecentObject3,
  Visit,
}

class ShopRecentObject2 implements ShopRecent {
  String? buyer;
  ShopAddress? to;
  String? code;
  Tags? tags;
}

typedef Tags = List<String>;

/// Does not hold an Order: its constraints stay.
///
/// Min properties: `2`
class ShopRecentObject3 implements ShopRecent {
  /// Min length: `3`
  IgataOmittable<Object?> x;
}

/// Holds Shop, and so its unions: no other member admits its values, and it stays, whichever is first.
class Visit implements ShopRecent {
  Shop? shop;
}

class Slip {
  String? no;
}

class Desk {
  String? name;
  DeskLast? last;
}

class DeskLast {
  Slips? slips;
  Desk? desk;
}

/// Reaches into Desk through a Slip: the members with it are compared once it is known.
typedef Slips = List<Slip>;

typedef Filter = Codes;

/// Reaches into Filter, which it is: Filter does not refer to itself through it.
typedef Codes = List<String>;

class Job {
  String? by;
}

class Crew {
  String? name;
  JobListOrString? work;
}

sealed class JobListOrString { // oneOf
  JobListOrStringJobList(List<Job>),
  JobListOrStringString(String),
}

/// Reaches into Crew, whose union has it: that has one variant for both lists, and is named after its members.
typedef Jobs = List<Job>;

/// Its stops, reached again from Tour while they are lowered, are written out.
class Trip {
  List<TripStopsItem>? stops;
}

class TripStopsItem {
  Tour? tour;
  TripStopsItemListOrString? more;
}

class Tour {
  List<TripStopsItem>? stops;
}

sealed class TripStopsItemListOrString { // oneOf
  TripStopsItemListOrStringTripStopsItemList(List<TripStopsItem>),
  TripStopsItemListOrStringString(String),
}

class Log {
  List<LogLinesItem>? lines;
}

class LogLinesItem {
  String? by;
}

/// Has its union while the lines of Log are lowered: it is one with that of Port.
class Ship {
  String? name;
  LogLinesItemListOrString? log;
}

sealed class LogLinesItemListOrString { // oneOf
  LogLinesItemListOrStringLogLinesItemList(List<LogLinesItem>),
  LogLinesItemListOrStringString(String),
}

class Port {
  LogLinesItemListOrString? log;
}

/// The variant of its tree is named by the list, which starts with the name of the union.
class Page {
  List<PageTreeItem>? tree;
}

sealed class PageTreeItem { // anyOf
  PageTreeItemString(String),
  PageTreeItemList(List<PageTreeItem>),
}

/// Its kids are lowered when Dog has them beside any list, which holds them.
class Ant {
  List<DogOrString>? kids;
}

sealed class DogOrString { // oneOf
  Dog,
  DogOrStringString(String),
}

class Dog implements DogOrString {
  List<Object?>? list;
}

/// So are its homes, a map.
class Town {
  Map<String, Home>? homes;
}

class Home {
  Map<String, Object?>? map;
}

/// Its eggs are a list in Hive, not a list of it, beside Eggs, a typedef that holds Hive's union.
class Bee {
  List<Hive>? eggs;
}

class Hive {
  HiveListOrEggsOrString? eggs;
}

sealed class HiveListOrEggsOrString { // anyOf
  HiveListOrEggsOrStringHiveList(List<Hive>),
  HiveListOrEggsOrStringEggs(Eggs),
  HiveListOrEggsOrStringString(String),
}

/// Min items: `1`
typedef Eggs = List<Hive>;

/// Its parks are a map alone, as no list is of one member only: no list holds them.
class City {
  Map<String, Park>? parks;
}

class Park {
  ParkNear? near;
}

sealed class ParkNear { // anyOf
  ParkNearParkMap(Map<String, Park>),
  ParkNearList(List<Object?>),
}

/// One class, of both members: Other, which it is lowered in, has it as its variant.
class Item implements Other {
  Other? other;
}

sealed class Other { // anyOf
  Item,
  OtherString(String),
}

/// So is the class of a tuple.
class Pair(String item1, Half item2) implements Half;

sealed class Half { // anyOf
  Pair,
  HalfString(String),
}

/// One variant of Team, which has it and a member of it.
class Lead implements Team {
  Team? team;
}

sealed class Team { // anyOf
  Lead,
  TeamString(String),
}

/// Has the first member of its step before the union: that notes no length, as the other states none.
class Path {
  PathStep? first;
  PathStep? step;
}

class PathStep {
  required String name;
  PathStep? next;
}
