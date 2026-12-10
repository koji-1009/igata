class Flag {
  IntOrBool? v;
}

sealed class IntOrBool { // oneOf
  IntOrBoolInt(int),
  IntOrBoolBool(bool),
}

class Amount {
  NumOrString? v;
}

sealed class NumOrString { // oneOf
  NumOrStringNum(num),
  NumOrStringString(String),
}

class Gone {
  String? w;
  absent 'v';
}

class Sealed {
  String? a;
  closed;
}

typedef Prefixed = Map<String, String>;

class Lookahead {
  Map<String, Object?> additionalProperties;
  absent 'z';
}

typedef Escaped = Map<String, Object?>;

/// Max items: `5`
typedef Window = List<Never>;

class Either {
  String? a;
  String? b;
}

class Kept {
  required String a;
}

class Pet {
  PetKind? kind;
}

enum PetKind {
  b('b'),
  c('c'),
}

typedef PetAgain = Pet;

class NotOneOf {
  List<String>? a;
  String? b;
}

enum Kind {
  a('a'),
  b('b'),
}

typedef OldKind = Kind;

typedef NewKind = Kind;

class Either2 {
  Either2Kind? kind;
}

enum Either2Kind {
  b('b'),
}
