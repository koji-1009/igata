enum Color implements ColorOrObj {
  red('red'),
  green('green'),
  blue('blue'),
}

class Base {
  Color? color;
}

/// The if of a property stated again is decided on the values the target lists.
class Restated {
  RestatedColor? color;
}

enum RestatedColor {
  green('green'),
  blue('blue'),
}

/// One that rejects no value listed adds nothing.
typedef Unchanged = Base;

/// Alone, no Dart type says it.
class Alone {
  IgataOmittable<Object?> color;
}

/// The type of Alone ignores it still.
class Both {
  BothColor? color;
}

enum BothColor {
  green('green'),
  blue('blue'),
}

class Shaded {
  ShadedShade? shade;
}

enum ShadedShade {
  dark('dark'),
  light('light'),
}

/// So where oneOf members list the values.
class Dark {
  DarkShade? shade;
}

enum DarkShade {
  dark('dark'),
}

enum Prio {
  $1(1),
  $2(2),
  $3(3),
}

/// Beside such a schema itself.
enum Later {
  $2(2),
  $3(3),
}

/// A not so, with null.
enum NotA { // or null
  bb('bb'),
}

sealed class ColorOrObj { // oneOf
  Color,
  ColorOrObjObject2,
}

class ColorOrObjObject2 implements ColorOrObj, OtherKindsA, OtherKindsB, OfThoseC {
  required String id;
}

/// Of a union with values that the not and the if ask nothing of.
class OtherKinds {
  OtherKindsA? a;
  OtherKindsB? b;
  ColorOrObj? c;
}

sealed class OtherKindsA { // oneOf
  OtherKindsAString,
  ColorOrObjObject2,
}

enum OtherKindsAString implements OtherKindsA {
  green('green'),
  blue('blue'),
}

sealed class OtherKindsB { // oneOf
  OtherKindsBString,
  ColorOrObjObject2,
}

enum OtherKindsBString implements OtherKindsB {
  green('green'),
  blue('blue'),
}

/// And stated again.
class OfThose {
  OfThoseC? c;
  OtherKindsA? a;
  OtherKindsB? b;
}

sealed class OfThoseC { // oneOf
  OfThoseCString,
  ColorOrObjObject2,
}

enum OfThoseCString implements OfThoseC {
  green('green'),
  blue('blue'),
}

class Outer {
  Base? base;
}

/// In a property of a property, of an allOf member.
class Deeper {
  DeeperBase? base;
}

class DeeperBase {
  DeeperBaseColor? color;
}

enum DeeperBaseColor {
  green('green'),
  blue('blue'),
}

/// In a property of an if whose sides are of one type.
class InIf {
  required Color color;
  String? x;
}

/// Dart cannot read the pattern, which so decides no value.
typedef Undecided = Base;
