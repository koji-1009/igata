/// A required key outside properties is typed by additionalProperties.
class Additional {
  required String a;
  Map<String, String> additionalProperties;
}

/// Or by the patterns it matches.
class Pattern {
  required String xA; // 'x-a'
  Map<String, String> additionalProperties;
}

/// A key no pattern matches, where additionalProperties is false, admits nothing.
typedef Unmatched = Never;

/// Every pattern it matches applies.
class Both {
  String get xa => 'v';
  Map<String, Object?> additionalProperties;
}

/// Without either, any value.
class Anything {
  required Object? a;
}
