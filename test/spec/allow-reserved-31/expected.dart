class GetFileWindow {
  String? from;
}

/// In 3.0 and 3.1, allowReserved applies to query parameters alone.
// GET /files/{path}
query getFile: GetFileOperation -> GetFileResult {
  required String path; // path
  String? q; // query allowReserved
  String? xQ; // header 'x-q'
  String? trail; // cookie
  GetFileWindow? window; // query form 'from': form explode allowReserved
  /// Done.
  204 GetFileResult204;
  unexpected GetFileResultUnexpected;
  other GetFileResultOther;
  future GetFileResultFuture;
  dataOrThrow: void;
}
