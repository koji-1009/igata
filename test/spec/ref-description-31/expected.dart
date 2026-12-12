// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  /// In 3.1, description next to $ref replaces the parameter's.
  int? page; // query
  /// Without a description next to $ref, the parameter's own.
  int? size; // query
  /// It replaces a request body's too.
  String? body; // text/plain
  /// ok
  200 PostItemsResult200 {
    /// It replaces a header's too.
    @Deprecated('deprecated by the API description')
    int? xRate; // 'X-Rate'
  }
  /// It replaces a response's too.
  201 PostItemsResult201;
  /// Without a description next to $ref, the response's own.
  202 PostItemsResult202;
  unexpected PostItemsResultUnexpected;
  other PostItemsResultOther;
  dataOrThrow: void;
}

// POST itemAdded
webhook postItemAdded: PostItemAddedWebhook -> PostItemAddedWebhookResponse {
  /// And a webhook response's.
  200 PostItemAddedWebhookResponse200;
}
