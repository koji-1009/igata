// GET /ping
query getPing: GetPingOperation -> GetPingResult {
  unexpected GetPingResultUnexpected;
  dataOrThrow: Never;
}
