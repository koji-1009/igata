// PUT /a
mutation requiredBody: RequiredBodyOperation -> RequiredBodyResult {
  required Never body; // application/json
  /// ok
  204 RequiredBodyResult204;
  unexpected RequiredBodyResultUnexpected;
  other RequiredBodyResultOther;
  dataOrThrow: void;
}

// POST /a
mutation optional: OptionalOperation -> OptionalResult {
  Null q; // query
  Null h; // header
  Null c; // cookie
  Null body; // application/json
  /// ok
  204 OptionalResult204;
  unexpected OptionalResultUnexpected;
  other OptionalResultOther;
  dataOrThrow: void;
}

// GET /b/{p}
query requiredParameters: RequiredParametersOperation -> RequiredParametersResult {
  required Never p; // path
  required Never q; // query
  required Never h; // header
  required Never c; // cookie
  /// ok
  204 RequiredParametersResult204;
  unexpected RequiredParametersResultUnexpected;
  other RequiredParametersResultOther;
  dataOrThrow: void;
}

// POST unmade
webhook postUnmade: PostUnmadeWebhook -> PostUnmadeWebhookResponse {
  required Never q; // query
  required Never body; // application/json
  /// ok
  204 PostUnmadeWebhookResponse204;
}
