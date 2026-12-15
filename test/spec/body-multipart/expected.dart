class PostFilesRequest {
  required IgataBinaryContent file;
  List<IgataBinaryContent>? pages;
  String? caption;
  String? raw;
}

class PostScansRequest {
  IgataBinaryContent? scan;
}

// POST /files
mutation postFiles: PostFilesOperation -> PostFilesResult {
  required PostFilesRequest body; // multipart/form-data
  /// uploaded
  201 PostFilesResult201;
  unexpected PostFilesResultUnexpected;
  other PostFilesResultOther;
  future PostFilesResultFuture;
  dataOrThrow: void;
}

// POST /scans
mutation postScans: PostScansOperation -> PostScansResult {
  PostScansRequest? body; // Multipart/Form-Data
  /// A media type's type and subtype are compared in any case: its parts are bytes too.
  201 PostScansResult201;
  unexpected PostScansResultUnexpected;
  other PostScansResultOther;
  future PostScansResultFuture;
  dataOrThrow: void;
}
