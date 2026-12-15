class Thing {
  required int id;
}

class Error {
  String? message;
}

// GET /things
query getThings: GetThingsOperation -> GetThingsResult {
  /// the things
  200 GetThingsResult200: Thing (application/json);
  /// none
  204 GetThingsResult204;
  /// not modified
  304 GetThingsResult304;
  /// error
  default GetThingsResultDefault: Error (application/json);
  unexpected GetThingsResultUnexpected; // 205
  other GetThingsResultOther;
  future GetThingsResultFuture;
  dataOrThrow: Thing?;
  dataOrNull: Thing?;
}

// PUT /things
mutation putThings: PutThingsOperation -> PutThingsResult {
  /// stored
  2XX PutThingsResult2XX: Thing (application/json);
  /// moved
  3XX PutThingsResult3XX;
  /// error
  default PutThingsResultDefault: Error (application/json);
  unexpected PutThingsResultUnexpected; // 204, 205
  other PutThingsResultOther;
  future PutThingsResultFuture;
  dataOrThrow: Thing;
  dataOrNull: Thing?;
}

// POST /things
mutation postThings: PostThingsOperation -> PostThingsResult {
  /// created
  201 PostThingsResult201: Thing (application/json);
  /// reset
  205 PostThingsResult205;
  /// error
  default PostThingsResultDefault;
  other PostThingsResultOther;
  future PostThingsResultFuture;
  dataOrThrow: Thing?;
  dataOrNull: Thing?;
}

// DELETE /things
mutation deleteThings: DeleteThingsOperation -> DeleteThingsResult {
  /// deleted
  200 DeleteThingsResult200: Thing (application/json);
  /// other
  2xx DeleteThingsResult2XX: Thing (application/json);
  /// missing
  404 DeleteThingsResult404;
  unexpected DeleteThingsResultUnexpected; // 204, 205
  other DeleteThingsResultOther;
  future DeleteThingsResultFuture;
  dataOrThrow: Thing;
  dataOrNull: Thing?;
}

// HEAD /things
query headThings: HeadThingsOperation -> HeadThingsResult {
  /// exists
  200 HeadThingsResult200;
  /// error
  default HeadThingsResultDefault;
  other HeadThingsResultOther;
  future HeadThingsResultFuture;
  dataOrThrow: void;
}
