class PostFormRequestMetaXMeta {
  String? a;
}

// POST /form
mutation postForm: PostFormOperation -> PostFormResult {
  Map<String, Object?>? body; // multipart/form-data
  PostFormRequestMetaXMeta? metaXMeta; // 'X-Meta' of 'meta'
  /// A body without a schema has the headers of its parts too; one of them alone may be declared in the models.
  204 PostFormResult204;
  unexpected PostFormResultUnexpected;
  other PostFormResultOther;
  future PostFormResultFuture;
  dataOrThrow: void;
}
