typedef Upload = String;

class PostUploadRequest {
  Upload? file;
}

sealed class PostUploadBody { // oneOf
  PostUploadBodyMultipart(PostUploadRequest),
  PostUploadBodyJson(Upload),
}

/// In 3.1, format has no effect on how content is encoded: format: binary is a string, in a part and a wildcard's body too.
// POST /upload
mutation postUpload: PostUploadOperation -> PostUploadResult {
  required PostUploadBody body; // multipart/form-data, */*
  String? contentType; // defaults: multipart/form-data, application/json
  /// ok
  200 PostUploadResult200: Uint8List (application/octet-stream);
  unexpected PostUploadResultUnexpected;
  other PostUploadResultOther;
  future PostUploadResultFuture;
  dataOrThrow: Uint8List;
  dataOrNull: Uint8List?;
}
