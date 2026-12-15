// GET /ping
query getPing: GetPingOperation -> GetPingResult {
  unexpected GetPingResultUnexpected;
  other GetPingResultOther;
  future GetPingResultFuture;
  dataOrThrow: Never;
}
