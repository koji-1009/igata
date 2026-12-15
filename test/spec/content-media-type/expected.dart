/// 3.1 marks file parts with contentMediaType instead of format: binary.
class PostAvatarsRequest {
  IgataBinaryContent? image;
  String? thumbnail;
  String? caption;
  String? meta;
  IgataBinaryContent? file;
  IgataBinaryContent? scan;
  String? encoded;
  List<IgataBinaryContent>? files;
}

// POST /avatars
mutation postAvatars: PostAvatarsOperation -> PostAvatarsResult {
  required PostAvatarsRequest body; // multipart/form-data
  /// stored
  204 PostAvatarsResult204;
  unexpected PostAvatarsResultUnexpected;
  other PostAvatarsResultOther;
  future PostAvatarsResultFuture;
  dataOrThrow: void;
}
