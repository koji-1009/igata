/// A string part that is not binary is text: the multipart body stays a reference.
class Profile {
  String? name;
}

/// A part any value can be is not bytes either.
typedef Fields = Map<String, Object?>;

// POST /profile
mutation postProfile: PostProfileOperation -> PostProfileResult {
  Profile? body; // multipart/form-data
  /// ok
  204 PostProfileResult204;
  unexpected PostProfileResultUnexpected;
  other PostProfileResultOther;
  future PostProfileResultFuture;
  dataOrThrow: void;
}

// POST /fields
mutation postFields: PostFieldsOperation -> PostFieldsResult {
  Fields? body; // multipart/form-data
  /// ok
  204 PostFieldsResult204;
  unexpected PostFieldsResultUnexpected;
  other PostFieldsResultOther;
  future PostFieldsResultFuture;
  dataOrThrow: void;
}
