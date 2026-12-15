/// A parameter named as a member of the operation's class is numbered: readsStream is one.
// GET /events
query listEvents: ListEventsOperation -> ListEventsResult {
  bool? readsStream2; // query 'reads_stream'
  /// ok
  204 ListEventsResult204;
  unexpected ListEventsResultUnexpected;
  other ListEventsResultOther;
  future ListEventsResultFuture;
  dataOrThrow: void;
}
