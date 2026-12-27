/// Pay has no name of its own: the multipart body is the one type made of it.
typedef Holder = String;

/// Reached by its anchor first, and by a pointer inside itself.
sealed class Expr { // oneOf
  ExprNot,
  ExprLeaf,
}

/// Not
class ExprNot implements Expr {
  required Expr not;
}

/// Leaf
class ExprLeaf implements Expr {
  required String value;
}

/// Reached by a multipart body.
sealed class Payment { // oneOf
  PaymentScan,
  PaymentBank,
}

/// Scan
class PaymentScan implements Payment {
  required String file;
}

/// Bank
class PaymentBank implements Payment, UploadRequest {
  required String iban;
}

/// Reached by a multipart body.
sealed class UploadRequest { // oneOf
  UploadRequestScan,
  PaymentBank,
}

/// Scan
class UploadRequestScan implements UploadRequest {
  required IgataBinaryContent file;
}

sealed class ScanRequest { // oneOf
  ScanRequestFile,
  ScanRequestSum,
}

/// File
class ScanRequestFile implements ScanRequest {
  required IgataBinaryContent f;
}

/// Sum
class ScanRequestSum implements ScanRequest {
  required String s;
}

// GET /rules
query getRule: GetRuleOperation -> GetRuleResult {
  /// The rule
  200 GetRuleResult200: Expr (application/json);
  unexpected GetRuleResultUnexpected;
  other GetRuleResultOther;
  future GetRuleResultFuture;
  dataOrThrow: Expr;
  dataOrNull: Expr?;
}

// POST /files
mutation upload: UploadOperation -> UploadResult {
  UploadRequest? body; // multipart/form-data
  /// Done
  204 UploadResult204;
  unexpected UploadResultUnexpected;
  other UploadResultOther;
  future UploadResultFuture;
  dataOrThrow: void;
}

// POST /scans
mutation scan: ScanOperation -> ScanResult {
  ScanRequest? body; // multipart/form-data
  /// Done
  204 ScanResult204;
  unexpected ScanResultUnexpected;
  other ScanResultOther;
  future ScanResultFuture;
  dataOrThrow: void;
}
