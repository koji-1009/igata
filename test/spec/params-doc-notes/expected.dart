/// Default: `10`
/// Minimum: `1`
typedef Size = int;

// GET /items
query listItems: ListItemsOperation -> ListItemsResult {
  /// Results per page.
  ///
  /// Default: `30`
  /// Minimum: `1`
  /// Maximum: `100`
  int? perPage; // query 'per_page'
  /// Max length: `256`
  String? q; // query
  /// A $ref schema's annotations are its declaration's.
  Size? size; // query
  /// A parameter with content has no schema of its own.
  String? filter; // query
  /// none
  204 ListItemsResult204;
  unexpected ListItemsResultUnexpected;
  other ListItemsResultOther;
  future ListItemsResultFuture;
  dataOrThrow: void;
}
