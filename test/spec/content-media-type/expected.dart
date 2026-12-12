/// 3.1 marks file parts with contentMediaType instead of format: binary.
class PostAvatarsRequest {
  BinaryContent? image;
  String? thumbnail;
  String? caption;
  String? meta;
  BinaryContent? file;
  BinaryContent? scan;
  String? encoded;
  List<BinaryContent>? files;
}

// POST /avatars
mutation postAvatars: PostAvatarsOperation -> PostAvatarsResult {
  required PostAvatarsRequest body; // multipart/form-data
  /// stored
  204 PostAvatarsResult204;
  unexpected PostAvatarsResultUnexpected;
  other PostAvatarsResultOther;
  dataOrThrow: void;
}
