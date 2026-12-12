class PostTokenRequest {
  String? code;
}

// POST /token
mutation postToken: PostTokenOperation -> PostTokenResult {
  required PostTokenRequest body; // application/x-www-form-urlencoded
  /// ok
  200 PostTokenResult200: String (application/x-www-form-urlencoded, multipart/mixed);
  unexpected PostTokenResultUnexpected;
  other PostTokenResultOther;
  dataOrThrow: String;
  dataOrNull: String?;
}
