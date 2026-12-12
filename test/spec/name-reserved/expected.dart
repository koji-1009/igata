typedef Blob = String;

typedef BinaryContent2 = String;

typedef Stream2 = String;

typedef ServerSentEvent2 = String;

typedef RequestParameterException2 = String;

typedef RequestBodyException2 = String;

class Record2 {
  String? file;
  Map<String, Object?>? rest;
}

typedef Paths = String;

typedef Schemas = String;

class Error {
  required String message;
}

typedef $2fa = bool;

typedef $ = String;

class PutFilesRequest {
  BinaryContent? file;
  Map<String, Object?>? rest;
}

// PUT /files
mutation putFiles: PutFilesOperation -> PutFilesResult {
  PutFilesRequest? body; // multipart/form-data
  /// ok
  204 PutFilesResult204;
  unexpected PutFilesResultUnexpected;
  other PutFilesResultOther;
  dataOrThrow: void;
}
