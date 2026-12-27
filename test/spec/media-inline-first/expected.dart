typedef Name = String;

/// Of media types whose types are one but for a typedef, the first says how it is written: no operation names Name.
// PUT /name
mutation putName: PutNameOperation -> PutNameResult {
  required String body; // application/json, application/vnd.a+json
  String? contentType; // default: application/json
  /// stored
  200 PutNameResult200: String (application/json, application/vnd.a+json);
  unexpected PutNameResultUnexpected;
  other PutNameResultOther;
  future PutNameResultFuture;
  dataOrThrow: String;
  dataOrNull: String?;
}
