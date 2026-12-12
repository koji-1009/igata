// PUT /items
mutation putItems: PutItemsOperation -> PutItemsResult {
  /// ok
  204 PutItemsResult204;
  unexpected PutItemsResultUnexpected;
  other PutItemsResultOther;
  dataOrThrow: void;
}

// PATCH /items
mutation patchItems: PatchItemsOperation -> PatchItemsResult {
  /// ok
  204 PatchItemsResult204;
  unexpected PatchItemsResultUnexpected;
  other PatchItemsResultOther;
  dataOrThrow: void;
}
