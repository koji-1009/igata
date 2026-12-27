typedef Name = String;

/// Of media types whose types are one but for a header's typedef, the first says how it is written: no operation names Name.
// GET /names
query getNames: GetNamesOperation -> GetNamesResult {
  /// names
  200 GetNamesResult200: Stream<({String value, String? xLang})> (multipart/mixed, multipart/related);
  unexpected GetNamesResultUnexpected;
  other GetNamesResultOther;
  future GetNamesResultFuture;
  dataOrThrow: Stream<({String value, String? xLang})>;
  dataOrNull: Stream<({String value, String? xLang})>?;
}
