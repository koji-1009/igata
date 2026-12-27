class Page {
  List<Object?>? items;
}

class Chunk {
  String? text;
}

// GET /chunks
query watchChunks: WatchChunksOperation -> WatchChunksResult {
  /// Pages of chunks
  200 WatchChunksResult200: Stream<IgataServerSentEvent> (text/event-stream);
  unexpected WatchChunksResultUnexpected;
  other WatchChunksResultOther;
  future WatchChunksResultFuture;
  dataOrThrow: Stream<IgataServerSentEvent>;
  dataOrNull: Stream<IgataServerSentEvent>?;
}
