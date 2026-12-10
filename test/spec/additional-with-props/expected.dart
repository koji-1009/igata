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
