// GET /a
query getA: GetAOperation -> GetAResult {
  /// no id
  200 GetAResult200;
  unexpected GetAResultUnexpected;
  dataOrThrow: void;
}

// PUT /a
mutation putA: PutAOperation -> PutAResult {
  /// empty id
  204 PutAResult204;
  unexpected PutAResultUnexpected;
  dataOrThrow: void;
}
