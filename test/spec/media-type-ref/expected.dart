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

sealed class GetEventsData200 { // oneOf
  GetEventsData200Events(Stream<GetEventsResponse200Item>),
  GetEventsData200JsonLines(Stream<Item>),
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
  200 GetEventsResult200: GetEventsData200 (text/event-stream, application/jsonl);
  unexpected GetEventsResultUnexpected;
  other GetEventsResultOther;
  future GetEventsResultFuture;
  dataOrThrow: GetEventsData200;
  dataOrNull: GetEventsData200?;
}
