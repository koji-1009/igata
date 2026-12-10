class PropertyUnion {
  StringOrInt? v;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

sealed class Choice { // oneOf
  ChoiceObject1,
  ChoiceObject2,
}

class ChoiceObject1 implements Choice {
  required String code;
  absent 'secret';
}

class ChoiceObject2 implements Choice {
  required String secret;
  absent 'code';
}

class Keyed {
  String? a;
  absent 'secret';
}

/// Min properties: `2`
class Pair {
  String? a;
  String? b;
}

/// Max properties: `1`
sealed class Single { // anyOf
  SingleObject1,
  SingleObject2,
}

class SingleObject1 implements Single {
  String? a;
  absent 'b';
}

class SingleObject2 implements Single {
  String? b;
  absent 'a';
}

class Shut {
  String? a;
  closed;
}

class Loose {
  String? a;
}

/// Min items: `2`
typedef Two = List<String>;

/// Max items: `1`
typedef One = List<String>;

typedef Head = List<String>;

typedef Strings = List<String>;

typedef Anything = List<Object?>;
