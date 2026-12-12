class PutItemsRequest {
  String? name;
}

// PUT /items
mutation putItems: PutItemsOperation -> PutItemsResult {
  PutItemsRequest? body; // application/json
  /// ok
  204 PutItemsResult204;
  unexpected PutItemsResultUnexpected;
  other PutItemsResultOther;
  dataOrThrow: void;
}

// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  Map<String, Never>? body; // application/x-www-form-urlencoded
  /// ok
  204 PostItemsResult204;
  unexpected PostItemsResultUnexpected;
  other PostItemsResultOther;
  dataOrThrow: void;
}

// PATCH /items
mutation patchItems: PatchItemsOperation -> PatchItemsResult {
  Object? body; // application/json
  /// ok
  204 PatchItemsResult204;
  unexpected PatchItemsResultUnexpected;
  other PatchItemsResultOther;
  dataOrThrow: void;
}
