// GET /orgs/{org}/repos/{repo}
query getOrgsByOrgReposByRepo: GetOrgsByOrgReposByRepoOperation -> GetOrgsByOrgReposByRepoResult {
  required String org; // path
  /// Repository name.
  required String repo; // path
  /// ok
  200 GetOrgsByOrgReposByRepoResult200;
  unexpected GetOrgsByOrgReposByRepoResultUnexpected;
  dataOrThrow: void;
}

// GET /users/{id}
query getUsersById: GetUsersByIdOperation -> GetUsersByIdResult {
  /// A path parameter is required whatever required says.
  required String id; // path
  /// ok
  200 GetUsersByIdResult200;
  unexpected GetUsersByIdResultUnexpected;
  dataOrThrow: void;
}
