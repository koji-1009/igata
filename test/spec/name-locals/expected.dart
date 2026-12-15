/// A property may be named as the parameter of `==`, what it calls, or the annotation its members take.
class Pair {
  required String other;
  bool? identical$; // 'identical'
  String? override$; // 'override'
}

/// A value may be named as the annotation its enum's members take.
sealed class Mode { // oneOf
  ModeInt(int),
  ModeString,
}

enum ModeString implements Mode {
  override$('override'),
  keep('keep'),
}

class SendFormRequest {
  String? a;
}

class UploadRequest {
  IgataBinaryContent? file;
}

/// Parameters may be named as what the generated methods declare.
// GET /search/{other}
query search: SearchOperation -> SearchResult {
  required String other; // path
  required String query; // query
  bool? identical$; // query 'identical'
  bool? override$; // query 'override'
  String? headers; // header
  String? baseUrl; // header
  String? cookies; // cookie
  /// searched
  204 SearchResult204;
  unexpected SearchResultUnexpected;
  other SearchResultOther;
  future SearchResultFuture;
  dataOrThrow: void;
}

// POST /forms
mutation sendForm: SendFormOperation -> SendFormResult {
  String? pairs; // header
  required SendFormRequest body; // application/x-www-form-urlencoded
  /// sent
  204 SendFormResult204;
  unexpected SendFormResultUnexpected;
  other SendFormResultOther;
  future SendFormResultFuture;
  dataOrThrow: void;
}

// POST /files
mutation upload: UploadOperation -> UploadResult {
  String? parts; // header
  String? content; // header
  String? bodyStream; // header
  String? type; // cookie
  required UploadRequest body; // multipart/form-data
  /// uploaded
  204 UploadResult204;
  unexpected UploadResultUnexpected;
  other UploadResultOther;
  future UploadResultFuture;
  dataOrThrow: void;
}
