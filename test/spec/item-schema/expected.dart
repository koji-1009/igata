class Event {
  String? id;
  String? name;
}

class EventInput {
  String? name;
}

typedef Count = int;

class GetEventsResponse202Item {
  required String data;
  String? event;
  int? retry;
}

/// A stream beside a whole array is a variant of its own.
sealed class GetEventsData206 { // oneOf
  GetEventsData206JsonSeq(Stream<Event>),
  GetEventsData206Json(List<Event>),
}

// GET /events
query getEvents: GetEventsOperation -> GetEventsResult {
  /// Each line is an Event.
  200 GetEventsResult200: Stream<Event> (application/jsonl);
  /// Each event is read from its object as its itemSchema's type.
  202 GetEventsResult202: Stream<GetEventsResponse202Item> (text/event-stream);
  /// Streams of a typedef and of the type it names are of one type.
  203 GetEventsResult203: Stream<Count> (application/jsonl, application/x-ndjson);
  /// A stream beside a whole array is a variant of its own.
  206 GetEventsResult206: GetEventsData206 (application/json-seq, application/json);
  /// Items with the same headers, in any order, are of one type.
  207 GetEventsResult207: Stream<({String value, Count xA, String xB})> (multipart/mixed, multipart/related);
  unexpected GetEventsResultUnexpected;
  other GetEventsResultOther;
  future GetEventsResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}

// PUT /events
mutation putEvents: PutEventsOperation -> PutEventsResult {
  Stream<String>? body; // multipart/mixed
  /// itemSchema types no other media type.
  200 PutEventsResult200: Object? (application/json);
  unexpected PutEventsResultUnexpected;
  other PutEventsResultOther;
  future PutEventsResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}

// POST /events
mutation postEvents: PostEventsOperation -> PostEventsResult {
  required Stream<EventInput> body; // application/x-ndjson
  /// Items are written in the write view.
  204 PostEventsResult204;
  unexpected PostEventsResultUnexpected;
  other PostEventsResultOther;
  future PostEventsResultFuture;
  dataOrThrow: void;
}
