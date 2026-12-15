@Deprecated('deprecated by the API description')
typedef Old = String;

class Thing {
  @Deprecated('deprecated by the API description')
  String? login;
  /// Use this instead of login.
  @Deprecated('deprecated by the API description')
  String? handle;
  String? current;
}

// PUT /things
mutation putThings: PutThingsOperation -> PutThingsResult {
  /// Use new.
  @Deprecated('deprecated by the API description')
  String? old; // query
  String? new$; // query 'new'
  String? body; // text/plain
  /// ok
  204 PutThingsResult204;
  unexpected PutThingsResultUnexpected;
  other PutThingsResultOther;
  future PutThingsResultFuture;
  dataOrThrow: void;
}

@Deprecated('deprecated by the API description')
// POST /things
mutation postThings: PostThingsOperation -> PostThingsResult {
  /// A Request Body Object has no deprecated.
  String? body; // text/plain
  /// ok
  204 PostThingsResult204;
  unexpected PostThingsResultUnexpected;
  other PostThingsResultOther;
  future PostThingsResultFuture;
  dataOrThrow: void;
}
