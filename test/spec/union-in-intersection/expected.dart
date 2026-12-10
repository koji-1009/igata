class Base {
  required String id;
}

class Extra {
  String? note;
}

class Mixed {
  required String id;
  String? note;
}

sealed class Tagged { // oneOf
  TaggedObject1,
  TaggedObject2,
}

class TaggedObject1 implements Tagged {
  required String name;
  String get kind => 'a';
}

class TaggedObject2 implements Tagged {
  required String name;
  TaggedObject2Kind? kind;
}

enum TaggedObject2Kind {
  b('b'),
}

class List2Item {
  String? note;
  required String id;
}

typedef List2 = List<List2Item>;

/// References are of their targets' kinds, and meet the other members kind by kind.
sealed class Both { // anyOf
  BothObject1,
  BothString,
}

class BothObject1 implements Both {
  required String id;
  String? note;
}

enum BothString implements Both {
  $(''),
}
