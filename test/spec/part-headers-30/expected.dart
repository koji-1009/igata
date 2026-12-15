class SendFileRequest {
  IgataBinaryContent? file;
}

class SendFileRequest2 {
  String? a;
}

sealed class SendFileBody { // oneOf
  SendFileBodyMultipart(SendFileRequest),
  SendFileBodyForm(SendFileRequest2),
}

class SendFileResponse200 {
  String? file;
}

// POST /files
mutation sendFile: SendFileOperation -> SendFileResult {
  SendFileBody? body; // multipart/mixed, application/x-www-form-urlencoded
  List<String>? fileXNames; // 'X-Names' of 'file'
  String? fileContentDisposition; // 'Content-Disposition' of 'file'
  /// 3.0 applies Encoding Objects to requests only; a form's headers are ignored, and a Content-Disposition of a multipart type but form-data is a header.
  200 SendFileResult200: SendFileResponse200 (multipart/mixed);
  unexpected SendFileResultUnexpected;
  other SendFileResultOther;
  future SendFileResultFuture;
  dataOrThrow: SendFileResponse200;
  dataOrNull: SendFileResponse200?;
}
