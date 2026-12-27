/// A tuple is a class of its items, whatever the serializer.
///
/// Min items: `2`
class Pair(String item1, int item2) implements PairOrText;

class Holder {
  /// Min items: `2`
  required HolderPair pair;
  List<Pair>? pairs;
  required Pair first;
  Pair? last;
  Map<String, List<Pair>>? byKey;
  /// Min items: `2`
  IgataOmittable<HolderOrNull?> orNull;
}

/// Min items: `2`
class HolderPair(List<String> item1, HolderPairItem2 item2);

class HolderPairItem2 {
  String? k;
}

/// Min items: `2`
class HolderOrNull(String item1, int item2);

/// Min items: `2`
class Marked(String item1, Null item2);

typedef Open = List<Object?>;

sealed class Shapes { // oneOf
  ShapesString(String),
  ShapesList2,
}

/// Min items: `2`
class ShapesList2(String item1, int item2) implements Shapes;

sealed class PairOrText { // oneOf
  PairOrTextString(String),
  Pair,
}

/// Min items: `2`
class GetPairsAt(int item1, int item2);

// GET /pairs
query getPairs: GetPairsOperation -> GetPairsResult {
  /// Min items: `2`
  GetPairsAt? at; // query
  /// ok
  200 GetPairsResult200: List<Pair> (application/json);
  unexpected GetPairsResultUnexpected;
  other GetPairsResultOther;
  future GetPairsResultFuture;
  dataOrThrow: List<Pair>;
  dataOrNull: List<Pair>?;
}
