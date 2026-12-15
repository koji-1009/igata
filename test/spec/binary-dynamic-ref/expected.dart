typedef Upload = String;

/// Its $dynamicRef reaches bytes: a part with it is bytes.
typedef Alias = Upload;

typedef UploadInner = String;

/// Its $ref resolves against its own $id and reaches bytes.
typedef UploadHolder = UploadInner;

class PostUploadRequest {
  IgataBinaryContent? alias;
  IgataBinaryContent? held;
}

// POST /upload
mutation postUpload: PostUploadOperation -> PostUploadResult {
  required PostUploadRequest body; // multipart/form-data
  /// ok
  204 PostUploadResult204;
  unexpected PostUploadResultUnexpected;
  other PostUploadResultOther;
  future PostUploadResultFuture;
  dataOrThrow: void;
}
