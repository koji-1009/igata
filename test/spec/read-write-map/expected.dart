/// An object with additionalProperties whose views differ in a property: two types, the write view a map.
class Labels {
  String? id;
  Map<String, String> additionalProperties;
}

/// An object with additionalProperties whose views differ in a property: two types, the write view a map.
typedef LabelsInput = Map<String, String>;

// POST /labels
mutation putLabels: PutLabelsOperation -> PutLabelsResult {
  LabelsInput? body; // application/json
  /// ok
  200 PutLabelsResult200: Labels (application/json);
  unexpected PutLabelsResultUnexpected;
  other PutLabelsResultOther;
  future PutLabelsResultFuture;
  dataOrThrow: Labels;
  dataOrNull: Labels?;
}
