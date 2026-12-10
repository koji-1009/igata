class Base {
  required String id;
}

class Extra {
  String? note;
}

class Both {
  required String id;
  String? note;
}

typedef Single = Base;

typedef Dup = Base;

class Described {
  /// The first description of a property is kept.
  String? id;
}
