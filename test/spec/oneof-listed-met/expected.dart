/// a is of both members of the oneOf, so of neither, also beside another union.
enum Beside {
  $1(1),
}

/// And where a reference reaches the two.
enum ByRef {
  $1(1),
}

/// A string of more than three characters is of one member.
sealed class Both { // anyOf
  BothString(String),
  BothInt(int),
}

/// The other union lists the values.
enum ListedByOther {
  $1(1),
  $2(2),
}

enum Color implements ColorOrObj, Positive, ColorOrObj2 {
  red('red'),
  green('green'),
}

class Obj implements ColorOrObj, Positive, ColorOrObj2 {
  required String id;
}

sealed class ColorOrObj { // oneOf
  Color,
  Obj,
  ColorOrObjInt,
}

enum ColorOrObjInt implements ColorOrObj {
  $0(0),
}

/// 0 is of both members. The members that lose no value are what they were.
sealed class Positive { // oneOf
  Color,
  Obj,
}

/// So is a union that is a member.
sealed class Nested { // oneOf
  ColorOrObj2,
  NestedInt,
}

sealed class ColorOrObj2 implements Nested { // oneOf
  Color,
  Obj,
}

enum NestedInt implements Nested {
  $1(1),
}

/// 1 is of both members, and null is left.
typedef NullLeft = Null;

/// And of the integers, those of the second.
enum OtherLeft { // or null
  $2(2),
}

/// null is of both members.
enum Nulls {
  a('a'),
  $1(1),
}
