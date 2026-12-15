typedef Filter = Map<String, Object?>;

/// OpenAPI 3.2 fields are no fields of a 3.1 document: $self, query, additionalOperations, in: querystring, a $ref as a Media Type Object, itemSchema.
// GET /r
query getR: GetROperation -> GetRResult {
  String? f; // query
  200 GetRResult200: Object? (application/json, text/event-stream);
  unexpected GetRResultUnexpected;
  other GetRResultOther;
  future GetRResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}
