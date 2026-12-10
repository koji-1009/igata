/// Values no member admits by its kind (null and false, for a string) are left out without a warning.
typedef Present2 = String;

class NotA {
  required Object? x;
}

enum RefListed {
  b('b'),
}

enum DynamicListed {
  b('b'),
}

typedef RefString = String;

class NotTrue {
  required Object? x;
}

enum RefBoolean {
  false$(false),
}

enum MemberBooleanOrNull { // or null
  false$(false),
}
