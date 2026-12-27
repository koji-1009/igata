class Problem {
  required String title;
}

/// bad
sealed class GetThingsData400 { // oneOf
  GetThingsData400Json(Problem),
  GetThingsData400Text(String),
}

// GET /things
query getThings: GetThingsOperation -> GetThingsResult {
  /// bad
  400 GetThingsResult400: GetThingsData400 (application/json, text/plain);
  /// missing
  404 GetThingsResult404: Problem (application/json);
  /// missing
  410 GetThingsResult410: Problem (application/json);
  unexpected GetThingsResultUnexpected;
  other GetThingsResultOther;
  future GetThingsResultFuture;
  dataOrThrow: Never;
}

// DELETE /things
mutation deleteThings: DeleteThingsOperation -> DeleteThingsResult {
  /// bad
  400 DeleteThingsResult400: GetThingsData400 (application/json, text/plain);
  unexpected DeleteThingsResultUnexpected;
  other DeleteThingsResultOther;
  future DeleteThingsResultFuture;
  dataOrThrow: Never;
}
