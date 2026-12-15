class Note {
  String? text;
}

sealed class PostImageBody { // oneOf
  PostImageBodyJson(Note),
  PostImageBodyBytes(IgataBinaryContent),
}

sealed class PutDraftBody { // oneOf
  PutDraftBodyJson(Note),
  PutDraftBodyText(String),
}

// POST /markdown
mutation renderMarkdown: RenderMarkdownOperation -> RenderMarkdownResult {
  String? contentType2; // query 'content_type'
  required String body; // text/plain, text/x-markdown
  String? contentType; // default: text/plain
  /// html
  200 RenderMarkdownResult200: String (text/html);
  unexpected RenderMarkdownResultUnexpected;
  other RenderMarkdownResultOther;
  future RenderMarkdownResultFuture;
  dataOrThrow: String;
  dataOrNull: String?;
}

// PUT /notes
mutation putNote: PutNoteOperation -> PutNoteResult {
  String? body; // text/*
  String? contentType; // default: text/plain
  /// stored
  204 PutNoteResult204;
  unexpected PutNoteResultUnexpected;
  other PutNoteResultOther;
  future PutNoteResultFuture;
  dataOrThrow: void;
}

// POST /notes
mutation postNote: PostNoteOperation -> PostNoteResult {
  required Note body; // application/json
  /// posted
  204 PostNoteResult204;
  unexpected PostNoteResultUnexpected;
  other PostNoteResultOther;
  future PostNoteResultFuture;
  dataOrThrow: void;
}

// PATCH /notes
mutation patchNote: PatchNoteOperation -> PatchNoteResult {
  required Note body; // application/merge-patch+json, application/json
  String? contentType; // default: application/merge-patch+json
  /// patched
  204 PatchNoteResult204;
  unexpected PatchNoteResultUnexpected;
  other PatchNoteResultOther;
  future PatchNoteResultFuture;
  dataOrThrow: void;
}

// PUT /images
mutation putImage: PutImageOperation -> PutImageResult {
  required IgataBinaryContent body; // image/*
  String? contentType; // default: none
  /// stored
  204 PutImageResult204;
  unexpected PutImageResultUnexpected;
  other PutImageResultOther;
  future PutImageResultFuture;
  dataOrThrow: void;
}

// POST /images
mutation postImage: PostImageOperation -> PostImageResult {
  required PostImageBody body; // application/json, image/*
  String? contentType; // defaults: application/json, none
  /// stored
  204 PostImageResult204;
  unexpected PostImageResultUnexpected;
  other PostImageResultOther;
  future PostImageResultFuture;
  dataOrThrow: void;
}

// PUT /any
mutation putAny: PutAnyOperation -> PutAnyResult {
  required Note body; // */*
  String? contentType; // default: application/json
  /// stored
  204 PutAnyResult204;
  unexpected PutAnyResultUnexpected;
  other PutAnyResultOther;
  future PutAnyResultFuture;
  dataOrThrow: void;
}

// POST /any
mutation postAny: PostAnyOperation -> PostAnyResult {
  required IgataBinaryContent body; // application/*
  String? contentType; // default: application/octet-stream
  /// stored
  204 PostAnyResult204;
  unexpected PostAnyResultUnexpected;
  other PostAnyResultOther;
  future PostAnyResultFuture;
  dataOrThrow: void;
}

// POST /forms
mutation postForm: PostFormOperation -> PostFormResult {
  required Note body; // multipart/*
  String? contentType; // default: multipart/form-data
  /// stored
  204 PostFormResult204;
  unexpected PostFormResultUnexpected;
  other PostFormResultOther;
  future PostFormResultFuture;
  dataOrThrow: void;
}

// PUT /drafts
mutation putDraft: PutDraftOperation -> PutDraftResult {
  required PutDraftBody body; // application/json, text/plain, application/merge-patch+json
  String? contentType; // defaults: application/json, text/plain
  /// stored
  204 PutDraftResult204;
  unexpected PutDraftResultUnexpected;
  other PutDraftResultOther;
  future PutDraftResultFuture;
  dataOrThrow: void;
}
