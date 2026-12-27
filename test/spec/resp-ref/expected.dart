class Problem {
  required String title;
}

class GetThingsResponse400 {
  Uint8List? file;
}

/// bad
sealed class GetThingsData400 { // oneOf
  GetThingsData400Json(Problem),
  GetThingsData400Text(String),
  GetThingsData400Multipart(GetThingsResponse400),
}

// GET /things
query getThings: GetThingsOperation -> GetThingsResult {
  /// bad
  400 GetThingsResult400: GetThingsData400 (application/json, text/plain, multipart/form-data);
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
  400 DeleteThingsResult400: GetThingsData400 (application/json, text/plain, multipart/form-data);
  unexpected DeleteThingsResultUnexpected;
  other DeleteThingsResultOther;
  future DeleteThingsResultFuture;
  dataOrThrow: Never;
}
