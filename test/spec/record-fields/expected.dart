/// Min items: `2`
class Pair(String item1, int item2) implements PairOrText;

class RecordField {
  /// Min items: `2`
  required RecordFieldA a;
}

/// Min items: `2`
class RecordFieldA(String item1, int item2);

class PairField {
  required Pair a;
}

class PairList {
  required List<Pair> a;
}

class PairListMap {
  required Map<String, List<Pair>> a;
}

class OptionalPair {
  Pair? a;
}

class OmittablePair {
  /// Min items: `2`
  IgataOmittable<OmittablePairA?> a;
}

/// Min items: `2`
class OmittablePairA(String item1, int item2);

sealed class PairOrText { // oneOf
  PairOrTextString(String),
  Pair,
}
