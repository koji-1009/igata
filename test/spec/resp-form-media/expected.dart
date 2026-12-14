class PostTokenRequest {
  String? code;
}

// POST /token
mutation postToken: PostTokenOperation -> PostTokenResult {
  required PostTokenRequest body; // application/x-www-form-urlencoded
  /// ok
  200 PostTokenResult200: Object? (application/x-www-form-urlencoded, multipart/mixed);
  unexpected PostTokenResultUnexpected;
  other PostTokenResultOther;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}
