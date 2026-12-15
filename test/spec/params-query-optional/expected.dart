// GET /search
query getSearch: GetSearchOperation -> GetSearchResult {
  String? q; // query
  List<String>? tags; // query
  /// ok
  200 GetSearchResult200;
  unexpected GetSearchResultUnexpected;
  other GetSearchResultOther;
  future GetSearchResultFuture;
  dataOrThrow: void;
}
