/// Text and XML bodies are read and sent as text, whatever the schema describes.
sealed class PutCountData200 { // oneOf
  PutCountData200Text(String),
  PutCountData200Json(int),
}

// PUT /count
mutation putCount: PutCountOperation -> PutCountResult {
  required String body; // text/plain
  /// Text and XML bodies are read and sent as text, whatever the schema describes.
  200 PutCountResult200: PutCountData200 (application/xml, application/atom+xml, text/csv, */*);
  unexpected PutCountResultUnexpected;
  other PutCountResultOther;
  future PutCountResultFuture;
  dataOrThrow: PutCountData200;
  dataOrNull: PutCountData200?;
}
