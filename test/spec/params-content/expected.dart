class GetSearchForm {
  String? a;
}

// GET /search
query getSearch: GetSearchOperation -> GetSearchResult {
  required String xMeta; // header 'X-Meta'
  String? filter; // query
  String? raw; // query
  String? tags; // query
  GetSearchForm? form; // query form
  /// ok
  200 GetSearchResult200;
  unexpected GetSearchResultUnexpected;
  other GetSearchResultOther;
  future GetSearchResultFuture;
  dataOrThrow: void;
}
