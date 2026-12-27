class Chunk {
  String? text;
}

class CreateChatRequest {
  bool? stream;
}

/// JSON, or events where stream is true.
sealed class CreateChatData200 { // oneOf
  CreateChatData200Json(Chunk),
  CreateChatData200Events(Stream<IgataServerSentEvent>),
}

sealed class SendLinesBody { // oneOf
  SendLinesBodyJson(List<Chunk>),
  SendLinesBodyJsonLines(Stream<Object?>),
  SendLinesBodyJsonSeq(Stream<Object?>),
}

sealed class PutNoteBody { // oneOf
  PutNoteBodyEvents(Stream<IgataServerSentEvent>),
  PutNoteBodyText(String),
}

// POST /chat
mutation createChat: CreateChatOperation -> CreateChatResult {
  required CreateChatRequest body; // application/json
  /// JSON, or events where stream is true.
  200 CreateChatResult200: CreateChatData200 (application/json, text/event-stream);
  unexpected CreateChatResultUnexpected;
  other CreateChatResultOther;
  future CreateChatResultFuture;
  dataOrThrow: CreateChatData200;
  dataOrNull: CreateChatData200?;
}

// GET /feed
query watchFeed: WatchFeedOperation -> WatchFeedResult {
  /// Events: the schema describes no event.
  200 WatchFeedResult200: Stream<IgataServerSentEvent> (text/event-stream);
  /// An error.
  default WatchFeedResultDefault: Chunk (application/json);
  unexpected WatchFeedResultUnexpected; // 204, 205, 304
  other WatchFeedResultOther;
  future WatchFeedResultFuture;
  dataOrThrow: Stream<IgataServerSentEvent>;
  dataOrNull: Stream<IgataServerSentEvent>?;
}

// GET /lines
query readLines: ReadLinesOperation -> ReadLinesResult {
  /// JSON Lines.
  200 ReadLinesResult200: Stream<Object?> (application/jsonl);
  /// NDJSON: the schema of the whole is not read.
  2XX ReadLinesResult2XX: Stream<Object?> (application/x-ndjson);
  unexpected ReadLinesResultUnexpected; // 204, 205
  other ReadLinesResultOther;
  future ReadLinesResultFuture;
  dataOrThrow: Stream<Object?>;
  dataOrNull: Stream<Object?>?;
}

// POST /lines
mutation sendLines: SendLinesOperation -> SendLinesResult {
  SendLinesBody? body; // application/json, application/jsonl, application/x-ndjson, application/json-seq
  String? contentType; // defaults: application/json, application/jsonl, application/json-seq
  /// sent
  204 SendLinesResult204;
  unexpected SendLinesResultUnexpected;
  other SendLinesResultOther;
  future SendLinesResultFuture;
  dataOrThrow: void;
}

// PATCH /lines
mutation patchLines: PatchLinesOperation -> PatchLinesResult {
  Stream<Object?>? body; // application/x-ndjson
  /// patched
  204 PatchLinesResult204;
  unexpected PatchLinesResultUnexpected;
  other PatchLinesResultOther;
  future PatchLinesResultFuture;
  dataOrThrow: void;
}

// GET /places
query listPlaces: ListPlacesOperation -> ListPlacesResult {
  /// A GeoJSON text sequence.
  200 ListPlacesResult200: Stream<Object?> (application/geo+json-seq);
  unexpected ListPlacesResultUnexpected;
  other ListPlacesResultOther;
  future ListPlacesResultFuture;
  dataOrThrow: Stream<Object?>;
  dataOrNull: Stream<Object?>?;
}

// PUT /notes
mutation putNote: PutNoteOperation -> PutNoteResult {
  required PutNoteBody body; // text/event-stream, text/plain
  /// A request's event stream is its events, text its string.
  204 PutNoteResult204;
  unexpected PutNoteResultUnexpected;
  other PutNoteResultOther;
  future PutNoteResultFuture;
  dataOrThrow: void;
}
