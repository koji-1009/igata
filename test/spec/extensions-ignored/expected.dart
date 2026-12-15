// GET /a
query getA: GetAOperation -> GetAResult {
  /// ok
  200 GetAResult200;
  /// A status after an extension is read too.
  404 GetAResult404;
  unexpected GetAResultUnexpected;
  other GetAResultOther;
  future GetAResultFuture;
  dataOrThrow: void;
}
