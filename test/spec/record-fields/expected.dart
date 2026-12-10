/// Min items: `2`
typedef Pair = (String, int);

class RecordField {
  /// Min items: `2`
  required (String, int) a;
}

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
  Omittable<(String, int)?> a;
}

sealed class PairOrText { // oneOf
  PairOrTextString(String),
  PairOrTextPair(Pair),
}
