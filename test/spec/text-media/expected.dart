// PUT /count
mutation putCount: PutCountOperation -> PutCountResult {
  required String body; // text/plain
  /// Text and XML bodies are read and sent as text, whatever the schema describes.
  200 PutCountResult200: Object? (application/xml, application/atom+xml, text/csv, */*);
  unexpected PutCountResultUnexpected;
  other PutCountResultOther;
  future PutCountResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}
