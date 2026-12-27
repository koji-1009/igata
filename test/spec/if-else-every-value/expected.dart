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
