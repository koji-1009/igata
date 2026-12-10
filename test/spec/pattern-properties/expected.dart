typedef Q = Map<String, int>;

typedef R = Map<String, Object?>;

class Escaped {
  String? name;
  Map<String, Object?> additionalProperties;
}

class EscapedRequired {
  required Object? xA; // 'x-a'
  Map<String, Object?> additionalProperties;
}

typedef NoValues = Map<String, Never>;

typedef NullableValues = Map<String, String?>;

/// A pattern's schema is located under patternProperties.
typedef Extensions = Map<String, Object?>;

class TaggedValue {
  String? rid;
  String? v;
}

typedef Tagged = Map<String, TaggedValue>;

class TaggedValueInput {
  String? v;
}

typedef TaggedInput = Map<String, TaggedValueInput>;
