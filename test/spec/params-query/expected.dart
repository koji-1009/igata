// GET /search
query getSearch: GetSearchOperation -> GetSearchResult {
  required String q; // query
  int? page; // query
  List<String>? tags; // query
  /// ok
  200 GetSearchResult200;
  unexpected GetSearchResultUnexpected;
  other GetSearchResultOther;
  future GetSearchResultFuture;
  dataOrThrow: void;
}
