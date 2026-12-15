class DeleteItemsRequest {
  String? accessToken; // 'access_token'
}

/// A request body on GET is left out, as on 3.1: a browser cannot send one.
// GET /items
query getItems: GetItemsOperation -> GetItemsResult {
  /// ok
  204 GetItemsResult204;
  unexpected GetItemsResultUnexpected;
  other GetItemsResultOther;
  future GetItemsResultFuture;
  dataOrThrow: void;
}

/// One on DELETE is kept, which APIs require although 3.0 has consumers ignore it.
// DELETE /items
mutation deleteItems: DeleteItemsOperation -> DeleteItemsResult {
  required DeleteItemsRequest body; // application/json
  /// ok
  204 DeleteItemsResult204;
  unexpected DeleteItemsResultUnexpected;
  other DeleteItemsResultOther;
  future DeleteItemsResultFuture;
  dataOrThrow: void;
}

/// So is one on OPTIONS.
// OPTIONS /items
query optionsItems: OptionsItemsOperation -> OptionsItemsResult {
  String? body; // text/plain
  /// ok
  204 OptionsItemsResult204;
  unexpected OptionsItemsResultUnexpected;
  other OptionsItemsResultOther;
  future OptionsItemsResultFuture;
  dataOrThrow: void;
}

/// On HEAD.
// HEAD /items
query headItems: HeadItemsOperation -> HeadItemsResult {
  /// ok
  204 HeadItemsResult204;
  unexpected HeadItemsResultUnexpected;
  other HeadItemsResultOther;
  future HeadItemsResultFuture;
  dataOrThrow: void;
}

// PATCH /items
mutation patchItems: PatchItemsOperation -> PatchItemsResult {
  String? body; // text/plain
  /// ok
  204 PatchItemsResult204;
  unexpected PatchItemsResultUnexpected;
  other PatchItemsResultOther;
  future PatchItemsResultFuture;
  dataOrThrow: void;
}

/// And on TRACE.
// TRACE /items
query traceItems: TraceItemsOperation -> TraceItemsResult {
  String? body; // text/plain
  /// ok
  204 TraceItemsResult204;
  unexpected TraceItemsResultUnexpected;
  other TraceItemsResultOther;
  future TraceItemsResultFuture;
  dataOrThrow: void;
}
