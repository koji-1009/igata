class GetAssetServers {
  String? url;
}

/// Empty servers are read as absent: its path item's apply.
// PUT /uploads
mutation replaceUpload: ReplaceUploadOperation -> ReplaceUploadResult {
  required Uri server; // ReplaceUploadServers
  String? server2; // query 'server'
  /// ok
  204 ReplaceUploadResult204;
  unexpected ReplaceUploadResultUnexpected;
  other ReplaceUploadResultOther;
  dataOrThrow: void;
}

servers ReplaceUploadServers {
  /// The upload host.
  server1() => 'https://uploads.example.com';
}

/// An operation's servers replace its path item's.
// POST /uploads
mutation upload: UploadOperation -> UploadResult {
  required Uri server; // UploadServers
  /// ok
  204 UploadResult204;
  unexpected UploadResultUnexpected;
  other UploadResultOther;
  dataOrThrow: void;
}

servers UploadServers {
  server1({String tenant = 'a' /* 'a' | 'b' */}) => 'https://{tenant}.files.example.com';
}

// GET /assets
query getAsset: GetAssetOperation -> GetAssetResult {
  required Uri server; // GetAssetServers2
  /// ok
  204 GetAssetResult204;
  unexpected GetAssetResultUnexpected;
  other GetAssetResultOther;
  dataOrThrow: void;
}

servers GetAssetServers2 {
  server1() => '/assets';
}

/// A path item's empty servers are read as absent too.
// GET /status
query getStatus: GetStatusOperation -> GetStatusResult {
  /// ok
  204 GetStatusResult204;
  unexpected GetStatusResultUnexpected;
  other GetStatusResultOther;
  dataOrThrow: void;
}

/// A webhook's servers are not read: the API sends it.
// POST ping
webhook postPing: PostPingWebhook -> PostPingWebhookResponse {
  /// ok
  204 PostPingWebhookResponse204;
}

servers {
  /// Each server of the document is a function, its variables named parameters.
  server1() => 'https://api.example.com';
  server2({String region = 'us' /* 'us' | 'eu' */, String basePath = 'v1' /* 'base-path' */}) => 'https://{region}.example.com/{base-path}';
  /// Only the strings an enum lists are values of a variable.
  server3({String port = '443' /* '443' */}) => 'https://ports.example.com:{port}';
  /// A relative URL is kept: it resolves against where the document is served.
  server4() => '/local';
}
