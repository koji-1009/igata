class GetReportResponse200 {
  num? total;
}

// GET /report
query getReport: GetReportOperation -> GetReportResult {
  /// report
  200 GetReportResult200: Object? (application/json, text/csv, application/pdf, image/*);
  unexpected GetReportResultUnexpected;
  dataOrThrow: Object?;
}
