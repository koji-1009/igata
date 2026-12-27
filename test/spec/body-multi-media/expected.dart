typedef Name = String;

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

sealed class PostTextsBody { // oneOf
  PostTextsBodyJson(Never),
  PostTextsBodyText(String),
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

/// A typedef is the type it names: one body.
// POST /names
mutation postNames: PostNamesOperation -> PostNamesResult {
  required Name body; // application/json, application/vnd.a+json
  String? contentType; // default: application/json
  /// created
  201 PostNamesResult201;
  unexpected PostNamesResultUnexpected;
  other PostNamesResultOther;
  future PostNamesResultFuture;
  dataOrThrow: void;
}

/// JSON that admits no value.
// POST /texts
mutation postTexts: PostTextsOperation -> PostTextsResult {
  required PostTextsBody body; // application/json, text/plain
  /// created
  201 PostTextsResult201;
  unexpected PostTextsResultUnexpected;
  other PostTextsResultOther;
  future PostTextsResultFuture;
  dataOrThrow: void;
}
