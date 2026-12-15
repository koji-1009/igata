/// In 3.2, allowReserved applies where a style percent-encodes: a path, a query, a form-style cookie; not a header or a cookie-style cookie.
// GET /files/{path}
query getFile: GetFileOperation -> GetFileResult {
  required String path; // path allowReserved
  String? q; // query allowReserved
  String? xQ; // header 'x-q'
  String? trail; // cookie allowReserved
  String? crumb; // cookie style cookie explode
  /// Done.
  204 GetFileResult204;
  unexpected GetFileResultUnexpected;
  other GetFileResultOther;
  future GetFileResultFuture;
  dataOrThrow: void;
}
