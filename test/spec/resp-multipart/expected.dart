/// Binary parts of any name, or their links.
sealed class GetFilesData200 { // oneOf
  GetFilesData200Multipart(Map<String, Uint8List>),
  GetFilesData200Json(Map<String, String>),
}

class GetScanResponse200 {
  required Uint8List image;
  List<Uint8List>? pages;
  List<String>? tags;
}

// GET /files
query getFiles: GetFilesOperation -> GetFilesResult {
  /// Binary parts of any name, or their links.
  200 GetFilesResult200: GetFilesData200 (multipart/form-data, application/json);
  unexpected GetFilesResultUnexpected;
  other GetFilesResultOther;
  future GetFilesResultFuture;
  dataOrThrow: GetFilesData200;
  dataOrNull: GetFilesData200?;
}

// GET /scan
query getScan: GetScanOperation -> GetScanResult {
  /// Its binary parts are bytes received; a styled part is read in its style.
  200 GetScanResult200: GetScanResponse200 (multipart/form-data);
  unexpected GetScanResultUnexpected;
  other GetScanResultOther;
  future GetScanResultFuture;
  dataOrThrow: GetScanResponse200;
  dataOrNull: GetScanResponse200?;
}
