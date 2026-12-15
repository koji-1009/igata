class PutFilesByIdResponse200 {
  String? id;
}

// PUT /files/{id}
mutation putFilesById: PutFilesByIdOperation -> PutFilesByIdResult {
  required String id; // path
  required IgataBinaryContent body; // application/octet-stream
  /// Binary media types are read as Uint8List whatever the schema says, text and XML as String; JSON and wildcards keep the schema. Of different types, data is Object?, with a note.
  200 PutFilesByIdResult200: Object? (image/png, application/vnd.api+json, text/html, application/xml, */*, application/*, Application/PDF; version=1.7);
  unexpected PutFilesByIdResultUnexpected;
  other PutFilesByIdResultOther;
  future PutFilesByIdResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}
