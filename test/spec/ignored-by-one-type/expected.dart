class IfIgnoredBefore {
  String? kind;
  IgataOmittable<Object?> x;
}

sealed class IfRead { // oneOf
  IfReadObject1,
  IfReadObject2,
}

class IfReadObject1 implements IfRead {
  String get kind => 'a';
  required String x;
}

class IfReadObject2 implements IfRead {
  String get kind => 'b';
}

sealed class IfReadFirst { // oneOf
  IfReadFirstObject1,
  IfReadFirstObject2,
}

class IfReadFirstObject1 implements IfReadFirst {
  String get kind => 'a';
  required String x;
}

class IfReadFirstObject2 implements IfReadFirst {
  String get kind => 'b';
}

class IfIgnoredAfter {
  String? kind;
  IgataOmittable<Object?> x;
}

class ElseIgnoredBefore {
  String? kind;
  required String code;
}

class ElseRead {
  String get kind => 'new';
  required String code;
}

class ElseReadFirst {
  String get kind => 'new';
  required String code;
}

class ElseIgnoredAfter {
  String? kind;
  required String code;
}

class NotIgnoredBefore {
  String? size;
}

class NotRead {
  String get size => 'm';
}

class NotReadFirst {
  String get size => 'm';
}

class NotIgnoredAfter {
  String? size;
}

class ReadByBoth {
  String get size => 'm';
}

class ReadByTwo {
  String get size => 's';
}

/// Its member's not is applied here, and wherever else it is referred to.
enum NotA {
  b('b'),
}

class InProperty {
  InPropertyP? p;
}

enum InPropertyP {
  c('c'),
}

enum InMember {
  c('c'),
  $1(1),
}

class InNames {
  String? c;
  absent 'a';
  closed;
}

/// Each object listed is decided by its keys.
enum ListedNames {
  value1(<String, Object?>{'c': 1}),
}

/// A string has no keys.
typedef NoNames = String;

/// Any value: no warning says that it ignores propertyNames, nor what is in it.
typedef AnyNames = Object?;

/// The size is any string from the document, so the not is ignored.
class Template {
  String? size;
}

/// The size is s or m here, so the not is applied.
class Sized {
  SizedSize? size;
}

enum SizedSize {
  m('m'),
}

/// Which keys are left depends on the if.
class Open {
  String? a;
}

/// It is decided for each value listed.
enum Listed {
  value1(<String, Object?>{'a': 'x'}),
}
