// GET /things
query getThings: GetThingsOperation -> GetThingsResult {
  /// success
  2XX GetThingsResult2XX: String (application/json);
  /// client error
  4XX GetThingsResult4XX: Map<String, Object?> (application/problem+json);
  unexpected GetThingsResultUnexpected; // 204, 205
  other GetThingsResultOther;
  future GetThingsResultFuture;
  dataOrThrow: String;
  dataOrNull: String?;
}
