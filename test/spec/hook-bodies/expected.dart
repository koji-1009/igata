class Item {
  required int id;
}

class GroupInvite implements Invite {
  required String group;
  String? to;
}

class GuildInvite implements Invite {
  required int guild;
  List<String>? to;
}

sealed class Invite { // oneOf
  GroupInvite,
  GuildInvite,
}

class PostUploadWebhookBody {
  BinaryContent? file;
  String? name;
  int? id;
  /// Min items: `2`
  PostUploadWebhookBodyPair? pair;
  List<Object?>? bag;
}

/// Min items: `2`
class PostUploadWebhookBodyPair(int item1, String item2);

sealed class PostReplyWebhookResponse200Content { // oneOf
  PostReplyWebhookResponse200ContentJson(Item),
  PostReplyWebhookResponse200ContentText(String),
}

class PostReplyWebhookResponse202Body {
  BinaryContent? file;
}

// POST text
webhook postText: PostTextWebhook -> PostTextWebhookResponse {
  /// Text, and events, which a request's are, are a String.
  required String body; // text/plain, text/event-stream
  /// ok
  204 PostTextWebhookResponse204;
}

// POST bytes
webhook postBytes: PostBytesWebhook -> PostBytesWebhookResponse {
  /// Received bytes are bytes.
  Uint8List? body; // application/octet-stream
  /// ok
  204 PostBytesWebhookResponse204;
}

// POST upload
webhook postUpload: PostUploadWebhook -> PostUploadWebhookResponse {
  /// A multipart body is its schema in the read view, its binary parts BinaryContent.
  required PostUploadWebhookBody body; // multipart/form-data
  /// ok
  204 PostUploadWebhookResponse204;
}

// POST lines
webhook postLines: PostLinesWebhook -> PostLinesWebhookResponse {
  required Stream<Item> body; // application/jsonl
  /// ok
  204 PostLinesWebhookResponse204;
}

// POST mixed
webhook postMixed: PostMixedWebhook -> PostMixedWebhookResponse {
  required Object? body; // application/json, text/plain
  /// ok
  204 PostMixedWebhookResponse204;
}

// POST same
webhook postSame: PostSameWebhook -> PostSameWebhookResponse {
  required Item body; // application/json, application/x-www-form-urlencoded
  /// ok
  204 PostSameWebhookResponse204;
}

// POST reply
webhook postReply: PostReplyWebhook -> PostReplyWebhookResponse {
  /// Media types of other kinds are a sealed class.
  200 PostReplyWebhookResponse200: PostReplyWebhookResponse200Content (application/json, text/plain);
  /// A range names the media type sent.
  201 PostReplyWebhookResponse201: BinaryContent (image/*) {
    String? contentType; // default: none
  }
  /// A multipart body in the write view.
  202 PostReplyWebhookResponse202: PostReplyWebhookResponse202Body (multipart/form-data);
  /// Sent as it is written.
  2XX PostReplyWebhookResponse2XX: Stream<Object?> (application/x-ndjson);
  /// No content, whatever the document gives it.
  204 PostReplyWebhookResponse204;
  /// Sent events are text.
  default PostReplyWebhookResponseDefault: String (text/event-stream);
}

// HEAD ping
webhook headPing: HeadPingWebhook -> HeadPingWebhookResponse {
  /// A response to HEAD has no content.
  200 HeadPingWebhookResponse200;
}

// POST invite
webhook postInvite: PostInviteWebhook -> PostInviteWebhookResponse {
  required Invite body; // application/x-www-form-urlencoded, multipart/form-data
  /// ok
  204 PostInviteWebhookResponse204;
}

// POST anything
webhook postAnything: PostAnythingWebhook -> PostAnythingWebhookResponse {
  required Object? body; // application/x-www-form-urlencoded, multipart/form-data
  /// ok
  204 PostAnythingWebhookResponse204;
}

// POST quiet
webhook postQuiet: PostQuietWebhook -> PostQuietWebhookResponse {
  /// Without responses, the responses have no variant.
  Object? body; // application/json
}
