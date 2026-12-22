class Tag {
  String? label;
  /// Min length: `1`
  /// Max length: `10`
  /// Pattern: `^[A-Z]`
  String? code;
  /// Unique items
  List<String>? aliases;
  int? size;
  /// Max length: `7`
  String? color;
  closed;
}

class Rest {
  String? id;
  String? note;
  Map<String, String> additionalProperties;
}

sealed class Mark { // anyOf
  MarkObject1,
  MarkString(String),
}

/// Max properties: `5`
class MarkObject1 implements Mark {
  /// Max length: `20`
  String? label;
}

sealed class Pair { // anyOf
  PairList1,
  PairString(String),
}

/// Min items: `2`
class PairList1(String item1, int item2) implements Pair;
