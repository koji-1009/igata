enum GetMeXVersion {
  $1('1'),
  $2('2'),
}

// GET /me
query getMe: GetMeOperation -> GetMeResult {
  required GetMeXVersion xVersion; // header 'x-version'
  String? session; // cookie
  /// ok
  200 GetMeResult200;
  unexpected GetMeResultUnexpected;
  other GetMeResultOther;
  future GetMeResultFuture;
  dataOrThrow: void;
}
