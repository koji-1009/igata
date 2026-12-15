// GET /items/{id}
query getItemsById: GetItemsByIdOperation -> GetItemsByIdResult {
  required int id; // path
  required int limit; // query
  String? xTrace; // header 'x-trace'
  String? limit2; // header 'limit'
  /// ok
  200 GetItemsByIdResult200;
  unexpected GetItemsByIdResultUnexpected;
  other GetItemsByIdResultOther;
  future GetItemsByIdResultFuture;
  dataOrThrow: void;
}

// DELETE /items/{id}
mutation deleteItemsById: DeleteItemsByIdOperation -> DeleteItemsByIdResult {
  required String id; // path
  int? limit; // query
  String? xTrace; // header 'x-trace'
  /// deleted
  204 DeleteItemsByIdResult204;
  unexpected DeleteItemsByIdResultUnexpected;
  other DeleteItemsByIdResultOther;
  future DeleteItemsByIdResultFuture;
  dataOrThrow: void;
}
