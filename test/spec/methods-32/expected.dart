class QueryRRequest {
  String? q;
}

// GET /r
query getR: GetROperation -> GetRResult {
  unexpected GetRResultUnexpected;
  other GetRResultOther;
  dataOrThrow: Never;
}

// QUERY /r
query queryR: QueryROperation -> QueryRResult {
  required QueryRRequest body; // application/json
  /// ok
  200 QueryRResult200: List<String> (application/json);
  unexpected QueryRResultUnexpected;
  other QueryRResultOther;
  dataOrThrow: List<String>;
  dataOrNull: List<String>?;
}

// COPY /r
mutation copyR: CopyROperation -> CopyRResult {
  /// copied
  204 CopyRResult204;
  unexpected CopyRResultUnexpected;
  other CopyRResultOther;
  dataOrThrow: void;
}

// LINK /r
mutation linkR: LinkROperation -> LinkRResult {
  required String body; // text/plain
  unexpected LinkRResultUnexpected;
  other LinkRResultOther;
  dataOrThrow: Never;
}

/// Methods are case-sensitive: this is not PATCH.
// Patch /r
mutation patchR: PatchROperation -> PatchRResult {
  unexpected PatchRResultUnexpected;
  other PatchRResultOther;
  dataOrThrow: Never;
}

// PURGE sync
webhook purgeSync: PurgeSyncWebhook -> PurgeSyncWebhookResponse {
  /// done
  204 PurgeSyncWebhookResponse204;
}
