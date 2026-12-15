class GetSearchForm {
  String? a;
}

class GetSearchResponse200XPage {
  String? next;
}

// GET /search
query getSearch: GetSearchOperation -> GetSearchResult {
  required String xMeta; // header 'X-Meta'
  String? filter; // query
  String? raw; // query
  String? tags; // query
  GetSearchForm? form; // query form
  /// ok
  200 GetSearchResult200 {
    GetSearchResponse200XPage? xPage; // 'X-Page' application/json
    /// A media type but JSON's is the text.
    String? xCount; // 'X-Count' text/plain
  }
  unexpected GetSearchResultUnexpected;
  other GetSearchResultOther;
  future GetSearchResultFuture;
  dataOrThrow: void;
}
