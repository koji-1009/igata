class DeleteApplicationsByClientIdGrantRequest {
  required String accessToken; // 'access_token'
}

// DELETE /applications/{client_id}/grant
mutation deleteApplicationsByClientIdGrant: DeleteApplicationsByClientIdGrantOperation -> DeleteApplicationsByClientIdGrantResult {
  required String clientId; // path 'client_id'
  required DeleteApplicationsByClientIdGrantRequest body; // application/json
  /// ok
  204 DeleteApplicationsByClientIdGrantResult204;
  unexpected DeleteApplicationsByClientIdGrantResultUnexpected;
  other DeleteApplicationsByClientIdGrantResultOther;
  dataOrThrow: void;
}
