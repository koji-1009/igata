/// A pattern of fixed text names its keys: properties after those declared; the other keys are dropped, as without patternProperties.
class Named {
  String? id;
  num? a;
  num? b;
}

/// A named key has the type of every pattern that matches it; the other patterns key the map of the other keys.
class NamedAndOthers {
  num? a;
  int? xB; // 'x-b'
  Map<String, int> additionalProperties;
}

/// A required key a pattern names is a required field where the pattern names it.
class NamedRequired {
  String? a;
  required String b;
  closed;
}

/// A key a member names meets what another member declares.
class NamedInAllOf {
  int? a;
  num? b;
}

/// propertyNames of a pattern of fixed text lists the keys it matches that its other keywords do not reject.
class NamesOwnPattern {
  String? a;
  String? c;
  closed;
}

/// Each key it lists has the type of the patterns that match it, or else additionalProperties'.
class NamesAndPatterns {
  String? xA; // 'x-a'
  int? id;
  closed;
}
