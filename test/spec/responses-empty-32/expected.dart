// GET /a
query getA: GetAOperation -> GetAResult {
  unexpected GetAResultUnexpected;
  dataOrThrow: Never;
}
