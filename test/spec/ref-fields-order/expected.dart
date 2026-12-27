class Row {
  String? id;
}

class Table {
  String? name;
  List<Row>? rows;
}

/// The items of its second property again, with what no Dart type says.
typedef Restated = Table;

/// With a property more, a class of its own, whose own properties are first.
class Added {
  List<Row>? rows;
  String? note;
  String? name;
}

/// Two lists of one type, whose notes are those of the same key.
class Pairs(PairsItem1 item1);

class PairsItem1 {
  PairsItem1A? a;
  PairsItem1B? b;
}

class PairsItem1A {
  /// Min length: `1`
  String? x;
  String? y;
}

class PairsItem1B {
  /// Max length: `9`
  String? p;
}

/// Its `p` is itself, whichever of the two the document has first.
class Alpha implements AlphaOrBeta { // or null
  IgataOmittable<AlphaOrBeta?> q;
  IgataOmittable<Alpha?> p;
}

class Beta implements AlphaOrBeta {
  IgataOmittable<Alpha?> p;
  IgataOmittable<AlphaOrBeta?> q;
}

sealed class AlphaOrBeta { // anyOf
  Alpha,
  Beta,
}
