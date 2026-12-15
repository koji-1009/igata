// GET /a
query getA: GetAOperation -> GetAResult {
  unexpected GetAResultUnexpected;
  other GetAResultOther;
  future GetAResultFuture;
  dataOrThrow: Never;
}
