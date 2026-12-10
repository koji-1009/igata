// GET /search
query getSearch: GetSearchOperation -> GetSearchResult {
  required String q; // query
  int? page; // query
  /// ok
  200 GetSearchResult200;
  unexpected GetSearchResultUnexpected;
  dataOrThrow: void;
}
