class PostNotesRequest {
  required String text;
}

class PostNotesRequest2 {
  String? text;
}

sealed class PostNotesBody { // oneOf
  PostNotesBodyJson(PostNotesRequest),
  PostNotesBodyText(String),
  PostNotesBodyForm(PostNotesRequest2),
}

// POST /notes
mutation postNotes: PostNotesOperation -> PostNotesResult {
  required PostNotesBody body; // application/json, text/plain, application/x-www-form-urlencoded
  /// created
  201 PostNotesResult201;
  unexpected PostNotesResultUnexpected;
  other PostNotesResultOther;
  future PostNotesResultFuture;
  dataOrThrow: void;
}
