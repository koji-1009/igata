class GetSearchSelector {
  String? foo;
  bool? bar;
}

class GetFormParamsForm {
  String? a;
}

// GET /search
query getSearch: GetSearchOperation -> GetSearchResult {
  /// Replaces the path item's querystring, whatever its name.
  required GetSearchSelector selector; // querystring form
  String? xId; // header 'x-id'
  /// ok
  200 GetSearchResult200;
  unexpected GetSearchResultUnexpected;
  other GetSearchResultOther;
  future GetSearchResultFuture;
  dataOrThrow: void;
}

// POST /search
mutation postSearch: PostSearchOperation -> PostSearchResult {
  String? old; // querystring
  /// ok
  204 PostSearchResult204;
  unexpected PostSearchResultUnexpected;
  other PostSearchResultOther;
  future PostSearchResultFuture;
  dataOrThrow: void;
}

// GET /json
query getJson: GetJsonOperation -> GetJsonResult {
  String? json; // querystring
  /// ok
  200 GetJsonResult200;
  unexpected GetJsonResultUnexpected;
  other GetJsonResultOther;
  future GetJsonResultFuture;
  dataOrThrow: void;
}

// GET /multipart
query getMultipart: GetMultipartOperation -> GetMultipartResult {
  String? parts; // querystring
  /// ok
  200 GetMultipartResult200;
  unexpected GetMultipartResultUnexpected;
  other GetMultipartResultOther;
  future GetMultipartResultFuture;
  dataOrThrow: void;
}

// GET /form-params
query getFormParams: GetFormParamsOperation -> GetFormParamsResult {
  GetFormParamsForm? form; // querystring form
  /// ok
  200 GetFormParamsResult200;
  unexpected GetFormParamsResultUnexpected;
  other GetFormParamsResultOther;
  future GetFormParamsResultFuture;
  dataOrThrow: void;
}
