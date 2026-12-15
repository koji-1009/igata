class Range {
  int? from;
  int? to;
}

class SearchFilter {
  List<int>? ids;
  Map<String, int>? range;
  String? q;
}

// GET /items/{ids}/{section}
query getItems: GetItemsOperation -> GetItemsResult {
  required List<String> ids; // path style label explode
  required String section; // path style matrix
  List<String>? tags; // query no explode
  List<int>? numbers; // query style pipeDelimited
  Map<String, String>? metadata; // query style deepObject explode
  String? redirect; // query allowReserved
  List<String>? xIds; // header 'x-ids' explode
  Range? xRange; // header 'x-range' form
  List<String>? prefs; // cookie no explode
  Range? window; // cookie form 'from': form
  /// Done.
  204 GetItemsResult204;
  unexpected GetItemsResultUnexpected;
  other GetItemsResultOther;
  future GetItemsResultFuture;
  dataOrThrow: void;
}

// GET /search
query search: SearchOperation -> SearchResult {
  SearchFilter? filter; // querystring form 'ids': pipeDelimited 'range': deepObject explode 'q': form explode
  /// Done.
  204 SearchResult204;
  unexpected SearchResultUnexpected;
  other SearchResultOther;
  future SearchResultFuture;
  dataOrThrow: void;
}
