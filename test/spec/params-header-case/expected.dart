/// Header names are case-insensitive, so X-Id replaces the path-level x-id.
// GET /a
query getA: GetAOperation -> GetAResult {
  String? xId; // header 'X-Id'
  /// ok
  200 GetAResult200;
  unexpected GetAResultUnexpected;
  other GetAResultOther;
  future GetAResultFuture;
  dataOrThrow: void;
}

/// Other names are case-sensitive, so ID is another query parameter; and only a header named Accept is left out.
// GET /b
query getB: GetBOperation -> GetBResult {
  int? id; // query
  String? id2; // query 'ID'
  String? accept; // query 'Accept'
  /// ok
  200 GetBResult200;
  unexpected GetBResultUnexpected;
  other GetBResultOther;
  future GetBResultFuture;
  dataOrThrow: void;
}
