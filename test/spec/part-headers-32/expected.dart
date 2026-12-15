class UploadRequest {
  required List<IgataBinaryContent> files;
  UploadRequestMeta? meta;
}

class UploadRequestMeta {
  String? title;
}

class UploadRequestMetaXTags {
  String? a;
}

class UploadResponse200 {
  List<Uint8List>? files;
  Map<String, Object?>? meta;
}

class SendNoteRequest {
  String? text;
}

sealed class SendNoteBody { // oneOf
  SendNoteBodyMultipart(SendNoteRequest),
  SendNoteBodyJson(Map<String, Object?>),
}

// POST /uploads
mutation upload: UploadOperation -> UploadResult {
  required UploadRequest body; // multipart/form-data
  /// Each file's checksum.
  required List<String> filesXChecksum; // 'X-Checksum' of 'files' each required
  int? metaXVersion; // 'X-Version' of 'meta'
  UploadRequestMetaXTags? metaXTags; // 'X-Tags' of 'meta' explode
  /// The parts' headers are getters.
  200 UploadResult200: UploadResponse200 (multipart/form-data) {
    List<String> filesXChecksum; // 'X-Checksum' of 'files' each required
    int? metaXVersion; // 'X-Version' of 'meta'
  }
  unexpected UploadResultUnexpected;
  other UploadResultOther;
  future UploadResultFuture;
  dataOrThrow: UploadResponse200;
  dataOrNull: UploadResponse200?;
}

// PUT /pages
mutation putPage: PutPageOperation -> PutPageResult {
  required List<Object?> body; // multipart/related; type="text/html"
  /// Use Content-Location instead of Content-ID
  Null part0ContentID; // 'Content-ID' of [0]
  required String part0ContentLocation; // 'Content-Location' of [0] required text/plain
  /// Use Content-Location instead of Content-ID
  List<Null>? itemsContentID; // 'Content-ID' of items each
  required List<String> itemsContentLocation; // 'Content-Location' of items each required text/plain
  /// By position, and past them.
  200 PutPageResult200: List<String> (multipart/related) {
    String? part0ContentLocation; // 'Content-Location' of [0] required text/plain
    List<String?> itemsContentLocation; // 'Content-Location' of items each
  }
  unexpected PutPageResultUnexpected;
  other PutPageResultOther;
  future PutPageResultFuture;
  dataOrThrow: List<String>;
  dataOrNull: List<String>?;
}

// GET /videos/{id}
query getRanges: GetRangesOperation -> GetRangesResult {
  required String id; // path
  /// Each range a record of its bytes and its headers.
  206 GetRangesResult206: Stream<({Uint8List value, String contentRange, int? xPart})> (multipart/byteranges);
  unexpected GetRangesResultUnexpected;
  other GetRangesResultOther;
  future GetRangesResultFuture;
  dataOrThrow: Stream<({Uint8List value, String contentRange, int? xPart})>;
  dataOrNull: Stream<({Uint8List value, String contentRange, int? xPart})>?;
}

// PUT /videos/{id}
mutation putRanges: PutRangesOperation -> PutRangesResult {
  required String id; // path
  Stream<({IgataBinaryContent value, String contentRange})>? body; // multipart/byteranges
  /// A stream's headers are each item's, required where every part's Encoding Object requires them.
  204 PutRangesResult204;
  unexpected PutRangesResultUnexpected;
  other PutRangesResultOther;
  future PutRangesResultFuture;
  dataOrThrow: void;
}

// POST /notes
mutation sendNote: SendNoteOperation -> SendNoteResult {
  required SendNoteBody body; // multipart/mixed, application/json
  String? textXLang; // 'X-Lang' of 'text' required
  /// A required header of one of several bodies is not required of the call.
  204 SendNoteResult204;
  unexpected SendNoteResultUnexpected;
  other SendNoteResultOther;
  future SendNoteResultFuture;
  dataOrThrow: void;
}
