/// Bytes are a string in JSON.
typedef Upload = String;

/// A part without bytes stays a reference.
class Meta implements PostUploadRequestChoice {
  String? name;
}

/// Parts an array repeats.
typedef Files = List<String>;

/// Bytes in a member are bytes.
sealed class Either { // oneOf
  EitherString(String),
  EitherInt(int),
}

/// So with null too.
typedef Maybe = String?;

/// But not in prefixItems: the part stays a reference.
typedef Pair = List<Object?>;

/// Pattern properties are parts too.
typedef Patterned = Map<String, Upload>;

/// And additional ones.
class Extra {
  String? name;
  Map<String, Upload> additionalProperties;
}

/// A form with a file part, written out where it is the parts.
class Form {
  Upload? file;
  String? name;
}

/// A part is bytes; an object part is JSON text.
class PostUploadRequest {
  IgataBinaryContent? file;
  List<IgataBinaryContent>? files;
  PostUploadRequestMeta? meta;
  Meta? info;
  List<IgataBinaryContent>? album;
  PostUploadRequestEither? either;
  IgataOmittable<IgataBinaryContent?> maybe;
  Pair? pair;
  PostUploadRequestChoice? choice;
}

class PostUploadRequestMeta {
  Upload? inner;
}

/// Bytes in a member are bytes.
sealed class PostUploadRequestEither { // oneOf
  PostUploadRequestEitherBytes(IgataBinaryContent),
  PostUploadRequestEitherInt(int),
}

sealed class PostUploadRequestChoice { // oneOf
  PostUploadRequestChoiceBytes(IgataBinaryContent),
  Meta,
}

class PostUploadRequest2 {
  Upload? data;
}

class PostUploadRequest3 {
  String? data;
}

sealed class PostUploadBody { // oneOf
  PostUploadBodyMultipart(PostUploadRequest),
  PostUploadBodyJson(PostUploadRequest2),
  PostUploadBodyForm(PostUploadRequest3),
  PostUploadBodyBytes(IgataBinaryContent),
}

class PostUploadResponse200 {
  String? raw;
}

/// A form with a file part, written out where it is the parts.
class PostFormsRequest {
  IgataBinaryContent? file;
  String? name;
}

/// And additional ones.
class PostFormsRequest2 {
  String? name;
  Map<String, IgataBinaryContent> additionalProperties;
}

sealed class PostFormsBody { // oneOf
  PostFormsBodyMultipart(PostFormsRequest),
  PostFormsBodyMultipart2(Map<String, IgataBinaryContent>),
  PostFormsBodyMultipart3(PostFormsRequest2),
  PostFormsBodyJson(Meta),
}

// POST /upload
mutation postUpload: PostUploadOperation -> PostUploadResult {
  /// Bytes are a string in a parameter.
  String? checksum; // query
  required PostUploadBody body; // multipart/form-data, application/json, application/x-www-form-urlencoded, */*
  String? contentType; // defaults: multipart/form-data, application/json, application/x-www-form-urlencoded, application/octet-stream
  /// ok
  200 PostUploadResult200: PostUploadResponse200 (application/json);
  unexpected PostUploadResultUnexpected;
  other PostUploadResultOther;
  future PostUploadResultFuture;
  dataOrThrow: PostUploadResponse200;
  dataOrNull: PostUploadResponse200?;
}

/// A JSON body of bytes is a string: only a wildcard's body is sent as it is.
// POST /digest
mutation postDigest: PostDigestOperation -> PostDigestResult {
  String? body; // application/json
  /// ok
  204 PostDigestResult204;
  unexpected PostDigestResultUnexpected;
  other PostDigestResultOther;
  future PostDigestResultFuture;
  dataOrThrow: void;
}

// POST /forms
mutation postForms: PostFormsOperation -> PostFormsResult {
  required PostFormsBody body; // multipart/form-data, multipart/mixed, multipart/related, */*
  String? contentType; // defaults: multipart/form-data, multipart/mixed, multipart/related, application/json
  /// ok
  204 PostFormsResult204;
  unexpected PostFormsResultUnexpected;
  other PostFormsResultOther;
  future PostFormsResultFuture;
  dataOrThrow: void;
}
