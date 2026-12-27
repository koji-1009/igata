/// type: boolean lists true and false, and if rejects true: a class where enabled is false or absent, and one where it is true.
sealed class Toggle { // oneOf
  ToggleObject1,
  ToggleObject2,
}

class ToggleObject1 implements Toggle {
  ToggleObject1Enabled? enabled;
  required String reason;
}

enum ToggleObject1Enabled {
  false$(false),
}

class ToggleObject2 implements Toggle {
  bool get enabled => true;
  String? reason;
}

/// An enum in if admits the values it lists and rejects the others: a class where kind is a, b or absent, and one where it is c.
sealed class Subset { // oneOf
  SubsetObject1,
  SubsetObject2,
}

class SubsetObject1 implements Subset {
  SubsetObject1Kind? kind;
  required String x;
}

enum SubsetObject1Kind {
  a('a'),
  b('b'),
}

class SubsetObject2 implements Subset {
  String get kind => 'c';
  String? x;
}

class Shape {
  ShapeKind? kind;
  num? radius;
}

enum ShapeKind {
  circle('circle'),
  square('square'),
}

/// The values come from an allOf member's $ref target alone.
sealed class Inherited { // oneOf
  InheritedObject1,
  InheritedObject2,
}

class InheritedObject1 implements Inherited {
  InheritedObject1Kind? kind;
  required num radius;
}

enum InheritedObject1Kind {
  circle('circle'),
}

class InheritedObject2 implements Inherited {
  String get kind => 'square';
  num? radius;
}

/// type: string in if rejects null: a class where size is a string or absent, and one where it is null.
sealed class Size { // oneOf
  SizeObject1,
  SizeObject2,
}

class SizeObject1 implements Size {
  SizeObject1Size? size;
  required num price;
}

enum SizeObject1Size {
  small('small'),
  large('large'),
}

class SizeObject2 implements Size {
  required Null size;
  num? price;
}

/// type: integer in if rejects the numbers that are not whole: a class where version is 1, 2 or absent, and one where it is 1.5.
sealed class Version { // oneOf
  VersionObject1,
  VersionObject2,
}

class VersionObject1 implements Version {
  VersionObject1Version? version;
  required String notes;
}

enum VersionObject1Version {
  $1(1),
  $2(2),
}

class VersionObject2 implements Version {
  num get version => 1.5;
  String? notes;
}

/// if compares numbers by value: its const 1.0 admits the enum's 1 and rejects 2: a class where code is 1 or absent, and one where it is 2.
sealed class Status { // oneOf
  StatusObject1,
  StatusObject2,
}

class StatusObject1 implements Status {
  StatusObject1Code? code;
  required Object? detail;
}

enum StatusObject1Code {
  $1(1),
}

class StatusObject2 implements Status {
  int get code => 2;
}

/// An if of a property's const null rejects its strings: a class where p is null and x is required, and one where p is a string.
sealed class IfNull { // oneOf
  IfNullObject1,
  IfNullObject2,
}

class IfNullObject1 implements IfNull {
  required Null p;
  required String x;
}

class IfNullObject2 implements IfNull {
  required String p;
  String? x;
}

/// A type of booleans and null lists its values, so if const true rejects false and null: a class where on is true and x is required, and one where on is false or null.
sealed class IfTrue { // oneOf
  IfTrueObject1,
  IfTrueObject2,
}

class IfTrueObject1 implements IfTrue {
  bool get on => true;
  required String x;
}

class IfTrueObject2 implements IfTrue {
  required IfTrueObject2On? on;
  String? x;
}

enum IfTrueObject2On {
  false$(false),
}

/// oneOf members that each list values list them together: an if on them asks x for a and y for b, a class each.
sealed class Described { // oneOf
  DescribedObject1,
  DescribedObject2,
}

class DescribedObject1 implements Described {
  /// The first.
  String get kind => 'a';
  required String x;
  String? y;
}

class DescribedObject2 implements Described {
  /// The second.
  String get kind => 'b';
  String? x;
  required String y;
}

/// Where a member lists no values, none are listed: an if on any string is ignored, with a warning.
class DescribedOpen {
  String? kind;
  String? x;
}

/// A not in the property's schema in if is read with the enum beside it: if admits a kind of a or none.
sealed class Excepted { // oneOf
  ExceptedObject1,
  ExceptedObject2,
}

class ExceptedObject1 implements Excepted {
  ExceptedObject1Kind? kind;
  required String x;
}

enum ExceptedObject1Kind {
  a('a'),
}

class ExceptedObject2 implements Excepted {
  required ExceptedObject2Kind kind;
  String? x;
}

enum ExceptedObject2Kind {
  b('b'),
  c('c'),
}

/// The values are those every schema that declares the property lists.
sealed class Narrowed { // oneOf
  NarrowedObject1,
  NarrowedObject2,
}

class NarrowedObject1 implements Narrowed {
  NarrowedObject1Kind? kind;
  required String x;
  String? y;
}

enum NarrowedObject1Kind {
  a('a'),
}

class NarrowedObject2 implements Narrowed {
  String get kind => 'b';
  String? x;
  required String y;
}

typedef Mode = String;

/// An enum beside a $ref lists the values where its target lists none.
sealed class Beside { // oneOf
  BesideObject1,
  BesideObject2,
}

class BesideObject1 implements Beside {
  BesideObject1Mode? mode;
  required int limit;
}

enum BesideObject1Mode {
  fast('fast'),
}

class BesideObject2 implements Beside {
  String get mode => 'safe';
  int? limit;
}

/// type: string in if rejects the numbers among the values: a class where level is auto or absent, and one where it is 1 or 2.
sealed class Level { // oneOf
  LevelObject1,
  LevelObject2,
}

class LevelObject1 implements Level {
  LevelObject1Level? level;
  String? manual;
}

enum LevelObject1Level {
  auto('auto'),
}

class LevelObject2 implements Level {
  required LevelObject2Level level;
  required String manual;
}

enum LevelObject2Level {
  $1(1),
  $2(2),
}

/// Numbers, which type names beside objects, pass if and then, which have object keywords only.
sealed class Amount { // oneOf
  AmountObject1,
  AmountNum(num),
}

sealed class AmountObject1 implements Amount { // oneOf
  AmountObject1Object1,
  AmountObject1Object2,
}

class AmountObject1Object1 implements AmountObject1 {
  AmountObject1Object1Unit? unit;
  required String currency;
}

enum AmountObject1Object1Unit {
  fixed('fixed'),
}

class AmountObject1Object2 implements AmountObject1 {
  String get unit => 'percent';
  String? currency;
}
