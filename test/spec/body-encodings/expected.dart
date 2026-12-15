class Note {
  String? text;
  List<String>? tags;
}

sealed class SendNoteBody { // oneOf
  SendNoteBodyMultipart(Note),
  SendNoteBodyMultipart2(Note),
  SendNoteBodyForm(Note),
  SendNoteBodyForm2(Note),
}

/// Media types of one kind and type with other encodings are other variants.
// POST /notes
mutation sendNote: SendNoteOperation -> SendNoteResult {
  required SendNoteBody body; // multipart/form-data, multipart/mixed, multipart/related, application/x-www-form-urlencoded, application/x-www-form-urlencoded; charset=utf-8
  String? contentType; // defaults: multipart/form-data, multipart/mixed, application/x-www-form-urlencoded, application/x-www-form-urlencoded; charset=utf-8
  /// sent
  204 SendNoteResult204;
  unexpected SendNoteResultUnexpected;
  other SendNoteResultOther;
  future SendNoteResultFuture;
  dataOrThrow: void;
}
