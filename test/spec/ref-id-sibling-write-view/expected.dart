class Item {
  String? name;
}

/// A $ref resolves against the $id beside it, in the write view too, where the readOnly key is left out.
class Tagged {
  String? name;
  int? id;
}

/// A $ref resolves against the $id beside it, in the write view too, where the readOnly key is left out.
typedef TaggedInput = Item;

// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  TaggedInput? body; // application/json
  /// Created
  204 PostItemsResult204;
  unexpected PostItemsResultUnexpected;
  other PostItemsResultOther;
  future PostItemsResultFuture;
  dataOrThrow: void;
}
