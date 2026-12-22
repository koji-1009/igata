class Rename {
  required String from;
  required String to;
}

/// A typedef that admits null says ? itself.
typedef Renames = List<Rename>?;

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
  future PutItemsResultFuture;
  dataOrThrow: void;
}

// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  Map<String, Never>? body; // application/x-www-form-urlencoded
  /// ok
  204 PostItemsResult204;
  unexpected PostItemsResultUnexpected;
  other PostItemsResultOther;
  future PostItemsResultFuture;
  dataOrThrow: void;
}

// PATCH /items
mutation patchItems: PatchItemsOperation -> PatchItemsResult {
  Object? body; // application/json
  /// ok
  204 PatchItemsResult204;
  unexpected PatchItemsResultUnexpected;
  other PatchItemsResultOther;
  future PatchItemsResultFuture;
  dataOrThrow: void;
}

// POST /renames
mutation postRenames: PostRenamesOperation -> PostRenamesResult {
  Renames body; // application/json
  /// ok
  204 PostRenamesResult204;
  unexpected PostRenamesResultUnexpected;
  other PostRenamesResultOther;
  future PostRenamesResultFuture;
  dataOrThrow: void;
}
