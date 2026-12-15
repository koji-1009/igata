/// Is it up: an operation under each path that shares it
// GET /health
query getHealth: GetHealthOperation -> GetHealthResult {
  200 GetHealthResult200: String (text/plain);
  unexpected GetHealthResultUnexpected;
  other GetHealthResultOther;
  future GetHealthResultFuture;
  dataOrThrow: String;
  dataOrNull: String?;
}

/// Is it up: an operation under each path that shares it
// GET /v2/health
query getV2Health: GetV2HealthOperation -> GetV2HealthResult {
  200 GetV2HealthResult200: String (text/plain);
  unexpected GetV2HealthResultUnexpected;
  other GetV2HealthResultOther;
  future GetV2HealthResultFuture;
  dataOrThrow: String;
  dataOrNull: String?;
}
