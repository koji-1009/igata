class GetReportResponse200 {
  num? total;
}

/// report
sealed class GetReportData200 { // oneOf
  GetReportData200Json(GetReportResponse200),
  GetReportData200Text(String),
  GetReportData200Bytes(Uint8List),
}

// GET /report
query getReport: GetReportOperation -> GetReportResult {
  /// report
  200 GetReportResult200: GetReportData200 (application/json, text/csv, application/pdf, image/*);
  unexpected GetReportResultUnexpected;
  other GetReportResultOther;
  future GetReportResultFuture;
  dataOrThrow: GetReportData200;
  dataOrNull: GetReportData200?;
}
