/// Values no member admits by its kind (null and false, for a string) are left out without a warning.
typedef Present2 = String;

sealed class NotA { // oneOf, or null
  NotAObject1,
  NotAList(List<Object?>),
  NotAString(String),
  NotANum(num),
  NotABool(bool),
}

class NotAObject1 implements NotA {
  required Object? x;
}

enum RefListed {
  b('b'),
}

enum DynamicListed {
  b('b'),
}

typedef RefString = String;

/// Of the booleans, not true leaves false.
enum OnlyFalse {
  false$(false),
}

/// And null beside it.
enum FalseOrNull { // or null
  false$(false),
}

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

enum RefBoolean {
  false$(false),
}

enum MemberBooleanOrNull { // or null
  false$(false),
}
