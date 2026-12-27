class Page {
  List<Object?>? items;
}

class Chunk {
  String? text;
}

class EventDetail {
  int? code;
}

class FilterInput {
  String? room;
}

// GET /chunks
query watchChunks: WatchChunksOperation -> WatchChunksResult {
  String? filter; // query
  /// A schema inside a resource
  202 WatchChunksResult202: Stream<IgataServerSentEvent> (text/event-stream);
  /// Pages of chunks
  200 WatchChunksResult200: Stream<IgataServerSentEvent> (text/event-stream);
  unexpected WatchChunksResultUnexpected;
  other WatchChunksResultOther;
  future WatchChunksResultFuture;
  dataOrThrow: Stream<IgataServerSentEvent>;
  dataOrNull: Stream<IgataServerSentEvent>?;
}
