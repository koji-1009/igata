class Item {
  required String name;
  int? id;
}

class ItemInput {
  required String name;
}

class PostItemsResponse201XFilter {
  String? q;
}

class GetEventsResponse200Item {
  Map<String, Object?> additionalProperties;
  absent 'data';
}

// POST /items
mutation postItems: PostItemsOperation -> PostItemsResult {
  String? filter; // query
  required ItemInput body; // application/json
  201 PostItemsResult201: Item (application/json) {
    PostItemsResponse201XFilter? xFilter; // 'X-Filter' application/json
  }
  unexpected PostItemsResultUnexpected;
  other PostItemsResultOther;
  future PostItemsResultFuture;
  dataOrThrow: Item;
  dataOrNull: Item?;
}

// GET /events
query getEvents: GetEventsOperation -> GetEventsResult {
  200 GetEventsResult200: Object? (text/event-stream, application/jsonl);
  unexpected GetEventsResultUnexpected;
  other GetEventsResultOther;
  future GetEventsResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}
