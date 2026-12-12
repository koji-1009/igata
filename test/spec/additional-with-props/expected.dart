class Labels {
  required int id;
  String? note;
  Map<String, String> additionalProperties;
}

class Loose {
  required int id;
  Map<String, Object?> additionalProperties;
}

class Closed {
  int? id;
  closed;
}

/// A property named as the field of the other keys is numbered.
class Named {
  String? additionalProperties2; // 'additional_properties'
  Map<String, int> additionalProperties;
}

/// Without that field, it keeps its name.
class NamedClosed {
  String? additionalProperties; // 'additional_properties'
  closed;
}
