class PostTokenRequest {
  String? code;
}

class PostTokenResponse200 {
  String? token;
}

/// ok
sealed class PostTokenData200 { // oneOf
  PostTokenData200Form(PostTokenResponse200),
  PostTokenData200Multipart(Map<String, Object?>),
}

// POST /token
mutation postToken: PostTokenOperation -> PostTokenResult {
  required PostTokenRequest body; // application/x-www-form-urlencoded
  /// ok
  200 PostTokenResult200: PostTokenData200 (application/x-www-form-urlencoded, multipart/mixed);
  unexpected PostTokenResultUnexpected;
  other PostTokenResultOther;
  future PostTokenResultFuture;
  dataOrThrow: PostTokenData200;
  dataOrNull: PostTokenData200?;
}
