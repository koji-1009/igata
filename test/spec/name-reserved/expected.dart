typedef Blob = String;

typedef BinaryContent = String;

typedef Stream2 = String;

typedef ServerSentEvent = String;

typedef PartHeader = String;

typedef TResult = String;

typedef IgataRawResponse2 = String;

typedef IgataTResult2 = String;

typedef T = String;

typedef R = String;

typedef IgataT2 = String;

typedef IgataR2 = String;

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
  IgataBinaryContent? file;
  Map<String, Object?>? rest;
}

// PUT /files
mutation putFiles: PutFilesOperation -> PutFilesResult {
  PutFilesRequest? body; // multipart/form-data
  /// ok
  204 PutFilesResult204;
  unexpected PutFilesResultUnexpected;
  other PutFilesResultOther;
  future PutFilesResultFuture;
  dataOrThrow: void;
}
