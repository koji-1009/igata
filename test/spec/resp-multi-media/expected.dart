typedef Name = String;

class GetReportResponse200 {
  num? total;
}

/// report
sealed class GetReportData200 { // oneOf
  GetReportData200Json(GetReportResponse200),
  GetReportData200Text(String),
  GetReportData200Bytes(Uint8List),
}

/// Two of one kind and type are one variant.
sealed class GetReportData401 { // oneOf
  GetReportData401Json(Name),
  GetReportData401Bytes(Uint8List),
}

/// JSON that admits no value.
sealed class GetReportData402 { // oneOf
  GetReportData402Json(Never),
  GetReportData402Text(String),
}

// GET /report
query getReport: GetReportOperation -> GetReportResult {
  /// report
  200 GetReportResult200: GetReportData200 (application/json, text/csv, application/pdf, image/*);
  /// A typedef is the type it names: one type.
  400 GetReportResult400: Name (application/json, text/plain);
  /// Two of one kind and type are one variant.
  401 GetReportResult401: GetReportData401 (application/json, application/vnd.a+json, application/pdf);
  /// JSON that admits no value.
  402 GetReportResult402: GetReportData402 (application/json, text/plain);
  unexpected GetReportResultUnexpected;
  other GetReportResultOther;
  future GetReportResultFuture;
  dataOrThrow: GetReportData200;
  dataOrNull: GetReportData200?;
}
