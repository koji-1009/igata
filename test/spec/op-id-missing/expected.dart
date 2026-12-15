// GET /a
query getA: GetAOperation -> GetAResult {
  /// no id
  200 GetAResult200;
  unexpected GetAResultUnexpected;
  other GetAResultOther;
  future GetAResultFuture;
  dataOrThrow: void;
}

// PUT /a
mutation putA: PutAOperation -> PutAResult {
  /// empty id
  204 PutAResult204;
  unexpected PutAResultUnexpected;
  other PutAResultOther;
  future PutAResultFuture;
  dataOrThrow: void;
}
