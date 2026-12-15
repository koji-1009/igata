class ClosedBase {
  String? a;
  Map<String, String> additionalProperties;
}

class Extended {
  String? a;
  String? xC; // 'x-c'
  Map<String, String> additionalProperties;
  absent 'b';
}

typedef PatternsAndRest = Map<String, Object?>;

/// Min properties: `2`
/// Max properties: `2`
class MinMaxProps {
  String? a;
}

/// Min items: `2`
/// Max items: `2`
typedef MinMaxItems = List<String>;

typedef ShortTuple = List<String>;

class TwoNames {
  IgataOmittable<Object?> b;
  closed;
}
