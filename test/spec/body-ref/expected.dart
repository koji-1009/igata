// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  required String body; // application/json
  /// created
  201 PostItemsResult201;
  unexpected PostItemsResultUnexpected;
  other PostItemsResultOther;
  future PostItemsResultFuture;
  dataOrThrow: void;
}
