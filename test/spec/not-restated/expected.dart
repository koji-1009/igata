enum Color implements ColorOrObj {
  red('red'),
  green('green'),
  blue('blue'),
}

class Base {
  required Color color;
  BaseSize? size;
}

enum BaseSize {
  s('s'),
  m('m'),
  l('l'),
}

/// The not of a property stated again is decided on the values the target lists.
class Restated {
  required RestatedColor color;
  BaseSize? size;
}

enum RestatedColor {
  green('green'),
  blue('blue'),
}

/// So it is in an allOf member.
class InMember {
  required Color color;
  InMemberSize? size;
}

enum InMemberSize {
  l('l'),
}

/// Alone, no Dart type says it.
class NoS {
  IgataOmittable<Object?> size;
}

/// The type of NoS ignores it still.
class Both {
  required Color color;
  BothSize? size;
}

enum BothSize {
  m('m'),
  l('l'),
}

/// One that rejects no value listed adds nothing.
typedef Unchanged = Base;

typedef Palette = List<Color>;

enum ColdItem {
  green('green'),
  blue('blue'),
}

/// The items of a list.
typedef Cold = List<ColdItem>;

typedef ByName = Map<String, Color>;

enum ColdByNameValue {
  green('green'),
  blue('blue'),
}

/// The values of a map.
typedef ColdByName = Map<String, ColdByNameValue>;

class Outer {
  Base? base;
}

/// In a property of a property, of an allOf member.
class Deeper {
  DeeperBase? base;
}

class DeeperBase {
  required Color color;
  DeeperBaseSize? size;
}

enum DeeperBaseSize {
  m('m'),
  l('l'),
}

/// In an if of which no value is left.
class Decided {
  String get kind => 'a';
  String? x;
}

/// In one whose sides are of one type.
class Same {
  required SameKind kind;
  String? x;
}

enum SameKind {
  a('a'),
  b('b'),
}

/// So deeper in it, and of a union.
class Inside {
  required InsideOf of;
}

sealed class InsideOf { // oneOf
  InsideOfObject1,
  InsideOfObject2,
}

class InsideOfObject1 implements InsideOf {
  required InsideOfObject1Kind kind;
}

enum InsideOfObject1Kind {
  a('a'),
  b('b'),
}

class InsideOfObject2 implements InsideOf {
  required InsideOfObject2Kind kind;
  required int n;
}

enum InsideOfObject2Kind {
  c('c'),
  d('d'),
}

/// And of a key that a map names.
class Others {
  String get kind => 'a';
  Map<String, OthersValue> additionalProperties;
}

enum OthersValue {
  a('a'),
  b('b'),
}

/// One that the values do not decide is ignored.
class Undecided {
  required String kind;
  String? x;
}

/// One in a value of the schema itself.
class Linked {
  required LinkedKind kind;
  LinkedNext? next;
}

enum LinkedKind {
  a('a'),
  b('b'),
}

class LinkedNext {
  String get kind => 'b';
  LinkedNext? next;
}

/// In an if in a side of another.
sealed class Nested { // oneOf
  NestedObject1,
  NestedObject2,
}

class NestedObject1 implements Nested {
  String get kind => 'a';
  required String x;
}

class NestedObject2 implements Nested {
  required NestedObject2Kind kind;
  absent 'x';
}

enum NestedObject2Kind {
  a('a'),
  b('b'),
}

/// In one that admits none of the values listed.
class Empty {
  String get kind => 'a';
  String? x;
}

/// In an if, the values the property lists.
sealed class Asked { // oneOf
  AskedObject1,
  AskedObject2,
}

class AskedObject1 implements Asked {
  String get kind => 'b';
  required String x;
}

class AskedObject2 implements Asked {
  String get kind => 'a';
  String? x;
}

/// Of one variant that lists the values and one that does not, ignored in one.
sealed class Either { // oneOf
  EitherObject1,
  EitherObject2,
}

class EitherObject1 implements Either {
  required EitherObject1Color color;
  BaseSize? size;
}

enum EitherObject1Color {
  green('green'),
  blue('blue'),
}

class EitherObject2 implements Either {
  String? color;
  required String name;
}

/// Of variants that all list the values.
sealed class Each { // oneOf
  EachObject1,
  EachObject2,
}

class EachObject1 implements Each {
  required EachObject1Color color;
  BaseSize? size;
}

enum EachObject1Color {
  green('green'),
  blue('blue'),
}

class EachObject2 implements Each {
  EachObject2Color? color;
  required String name;
}

enum EachObject2Color {
  black('black'),
}

/// Of oneOf members that list the values, with null.
enum NotA { // or null
  bb('bb'),
}

sealed class ColorOrObj { // oneOf
  Color,
  ColorOrObjObject2,
}

class ColorOrObjObject2 implements ColorOrObj, OtherKindsA, OfThoseB {
  required String id;
}

/// Of a union with values that the not asks nothing of.
class OtherKinds {
  OtherKindsA? a;
  ColorOrObj? b;
}

sealed class OtherKindsA { // oneOf
  OtherKindsAString,
  ColorOrObjObject2,
}

enum OtherKindsAString implements OtherKindsA {
  green('green'),
  blue('blue'),
}

/// And stated again.
class OfThose {
  OfThoseB? b;
  OtherKindsA? a;
}

sealed class OfThoseB { // oneOf
  OfThoseBString,
  ColorOrObjObject2,
}

enum OfThoseBString implements OfThoseB {
  green('green'),
  blue('blue'),
}
