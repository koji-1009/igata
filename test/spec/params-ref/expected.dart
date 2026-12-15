/// Minimum: `1`
typedef PageNumber = int;

// GET /items
query getItems: GetItemsOperation -> GetItemsResult {
  required int size; // query
  PageNumber? page; // query
  /// ok
  200 GetItemsResult200;
  unexpected GetItemsResultUnexpected;
  other GetItemsResultOther;
  future GetItemsResultFuture;
  dataOrThrow: void;
}
