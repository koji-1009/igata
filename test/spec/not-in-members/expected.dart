/// A not in an allOf member is read with the value: of the values the schema lists, those it lists are left out.
enum Nested {
  b('b'),
}

/// Alone, no Dart type leaves them out of every value: ignored, with a warning.
typedef NotAC = Object?;

/// Through a $ref, the target's not is read with the value too; the target's own type ignores it still.
enum ViaRef {
  b('b'),
}

/// And through a $dynamicRef.
enum ViaDynamicRef {
  b('b'),
}

/// Of every value, false is left of the booleans.
sealed class NotTrue { // oneOf, or null
  NotTrueObject1,
  NotTrueList(List<Object?>),
  NotTrueString(String),
  NotTrueNum(num),
  NotTrueBool,
}

class NotTrueObject1 implements NotTrue {
  required Object? x;
}

enum NotTrueBool implements NotTrue {
  false$(false),
}

/// So of a boolean beside a $ref to it.
enum RefBoolean {
  false$(false),
}

/// Or beside a member that is one, and null, which it leaves too.
enum MemberBooleanOrNull { // or null
  false$(false),
}

/// Objects whose kind is any value but a: ignored alone.
typedef NotA = Map<String, Object?>;

/// Beside a kind of a or b, b is left: required, as not leaves out the objects without it.
class Picked {
  String get kind => 'b';
}

/// The arrays properties admits are what not leaves out, and of a boolean flag, false is left.
class Flag {
  bool get flag => false;
}

/// Where the schema with it does not say it either, it is ignored, with a warning.
typedef Stays = String;
