/// A stream whose items admit no value has none; the code that would send one is dead.
// PUT /parts
mutation putParts: PutPartsOperation -> PutPartsResult {
  Stream<({Never value, String? xLang})>? body; // multipart/mixed
  /// none
  200 PutPartsResult200: Stream<({Never value, String? xLang})> (multipart/mixed);
  unexpected PutPartsResultUnexpected;
  other PutPartsResultOther;
  future PutPartsResultFuture;
  dataOrThrow: Stream<({Never value, String? xLang})>;
  dataOrNull: Stream<({Never value, String? xLang})>?;
}
