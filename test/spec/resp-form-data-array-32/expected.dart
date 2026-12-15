// GET /scan
query getScan: GetScanOperation -> GetScanResult {
  /// Its parts by position, which need no names.
  200 GetScanResult200: List<Uint8List> (multipart/form-data);
  unexpected GetScanResultUnexpected;
  other GetScanResultOther;
  future GetScanResultFuture;
  dataOrThrow: List<Uint8List>;
  dataOrNull: List<Uint8List>?;
}
