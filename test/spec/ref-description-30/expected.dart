// GET /items
query getItems: GetItemsOperation -> GetItemsResult {
  /// The parameter's own description.
  int? page; // query
  /// ok
  204 GetItemsResult204 {
    /// The header's own description.
    int? xRate; // 'X-Rate'
  }
  unexpected GetItemsResultUnexpected;
  other GetItemsResultOther;
  future GetItemsResultFuture;
  dataOrThrow: void;
}
