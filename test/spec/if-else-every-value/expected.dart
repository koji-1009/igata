enum Letter {
  a('a'),
  b('b'),
}

class Shape {
  required String x;
}

sealed class Code { // anyOf
  CodeString(String),
  CodeInt(int),
}

sealed class Labeled { // anyOf
  LabeledString(String),
  LabeledObject2,
}

class LabeledObject2 implements Labeled {
  String? x;
}

/// Min items: `1`
typedef ShortOrNone = List<String>;

/// The if admits every list, and else no string: no value is left to else.
sealed class TextOrNone { // oneOf
  TextOrNoneStringList(List<String>),
  TextOrNoneString(String),
}

/// An if in an allOf that every object passes is then alone.
class InMember {
  required Object? a;
}

/// So is one whose properties admit any value.
class AnyProperty {
  required String x;
  IgataOmittable<Anything?> z;
}

sealed class Anything { // oneOf, or null
  AnythingObject1,
  AnythingList(List<Object?>),
  AnythingString(String),
  AnythingNum(num),
  AnythingBool(bool),
}

class AnythingObject1 implements Anything {
  IgataOmittable<Anything?> inner;
}

/// Or whose items do.
///
/// Min items: `1`
typedef AnyItems = List<String>;
