class Item {
  required String name;
}

// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  /// The item to create.
  required Item body; // application/json
  /// created
  201 PostItemsResult201;
  unexpected PostItemsResultUnexpected;
  other PostItemsResultOther;
  future PostItemsResultFuture;
  dataOrThrow: void;
}
