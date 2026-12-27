class PutFilesByIdResponse200 {
  String? id;
}

/// Binary media types are read as Uint8List whatever the schema says, text and XML as String; JSON and wildcards keep the schema. Of different types, data is a sealed class with a variant for each kind and type.
sealed class PutFilesByIdData200 { // oneOf
  PutFilesByIdData200Bytes(Uint8List),
  PutFilesByIdData200Json(PutFilesByIdResponse200),
  PutFilesByIdData200Text(String),
  PutFilesByIdData200Json2(String),
  PutFilesByIdData200Json3(num),
}

// PUT /files/{id}
mutation putFilesById: PutFilesByIdOperation -> PutFilesByIdResult {
  required String id; // path
  required IgataBinaryContent body; // application/octet-stream
  /// Binary media types are read as Uint8List whatever the schema says, text and XML as String; JSON and wildcards keep the schema. Of different types, data is a sealed class with a variant for each kind and type.
  200 PutFilesByIdResult200: PutFilesByIdData200 (image/png, application/vnd.api+json, text/html, application/xml, */*, application/*, Application/PDF; version=1.7);
  unexpected PutFilesByIdResultUnexpected;
  other PutFilesByIdResultOther;
  future PutFilesByIdResultFuture;
  dataOrThrow: PutFilesByIdData200;
  dataOrNull: PutFilesByIdData200?;
}
