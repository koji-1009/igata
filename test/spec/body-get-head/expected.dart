class DeleteItemsRequest {
  String? expand;
}

// GET /items
query getItems: GetItemsOperation -> GetItemsResult {
  /// ok
  204 GetItemsResult204;
  unexpected GetItemsResultUnexpected;
  dataOrThrow: void;
}

// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  String? body; // application/json
  /// ok
  204 PostItemsResult204;
  unexpected PostItemsResultUnexpected;
  dataOrThrow: void;
}

// DELETE /items
mutation deleteItems: DeleteItemsOperation -> DeleteItemsResult {
  DeleteItemsRequest? body; // application/x-www-form-urlencoded
  /// ok
  204 DeleteItemsResult204;
  unexpected DeleteItemsResultUnexpected;
  dataOrThrow: void;
}

// HEAD /items
query headItems: HeadItemsOperation -> HeadItemsResult {
  /// ok
  204 HeadItemsResult204;
  unexpected HeadItemsResultUnexpected;
  dataOrThrow: void;
}

// GET /search
query getSearch: GetSearchOperation -> GetSearchResult {
  /// ok
  204 GetSearchResult204;
  unexpected GetSearchResultUnexpected;
  dataOrThrow: void;
}

// GET ping
webhook getPing: GetPingWebhook -> GetPingWebhookResponse {
  /// A webhook's on GET is kept, as the API sends it.
  required String body; // application/json
  /// ok
  204 GetPingWebhookResponse204;
}
