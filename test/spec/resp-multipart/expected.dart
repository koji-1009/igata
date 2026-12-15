class GetScanResponse200 {
  required Uint8List image;
  List<Uint8List>? pages;
  List<String>? tags;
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
