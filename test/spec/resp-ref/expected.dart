class Problem {
  required String title;
}

// GET /things
query getThings: GetThingsOperation -> GetThingsResult {
  /// missing
  404 GetThingsResult404: Problem (application/json);
  /// missing
  410 GetThingsResult410: Problem (application/json);
  unexpected GetThingsResultUnexpected;
  other GetThingsResultOther;
  future GetThingsResultFuture;
  dataOrThrow: Never;
}
