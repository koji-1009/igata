// GET /ping
query getPing: GetPingOperation -> GetPingResult {
  unexpected GetPingResultUnexpected;
  other GetPingResultOther;
  dataOrThrow: Never;
}
