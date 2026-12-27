class GroupInvite implements GroupInviteOrGuildInvite, AttachRequest {
  required String group;
}

class GuildInvite implements GroupInviteOrGuildInvite {
  required int guild;
}

class Attachment {
  required String file;
}

sealed class GroupInviteOrGuildInvite { // anyOf
  GroupInvite,
  GuildInvite,
}

sealed class InviteUsersRequest { // anyOf
  InviteUsersRequestObject1,
  InviteUsersRequestObject2,
}

class InviteUsersRequestObject1 implements InviteUsersRequest {
  IgataBinaryContent? users;
  required String group;
}

class InviteUsersRequestObject2 implements InviteUsersRequest {
  IgataBinaryContent? users;
  required int guild;
}

sealed class AttachRequest { // oneOf
  AttachRequestObject1,
  GroupInvite,
}

class AttachRequestObject1 implements AttachRequest {
  required IgataBinaryContent file;
}

class ScanRequest {
  required IgataBinaryContent file;
}

/// One class is left of its members, documented as the schema.
///
/// Max properties: `7`
class UploadRequest {
  IgataBinaryContent? file;
  String? label;
}

// POST /invites
mutation createInvite: CreateInviteOperation -> CreateInviteResult {
  required GroupInviteOrGuildInvite body; // multipart/form-data
  /// created
  204 CreateInviteResult204;
  unexpected CreateInviteResultUnexpected;
  other CreateInviteResultOther;
  future CreateInviteResultFuture;
  dataOrThrow: void;
}

// POST /invites/users
mutation inviteUsers: InviteUsersOperation -> InviteUsersResult {
  required InviteUsersRequest body; // multipart/form-data
  /// created
  204 InviteUsersResult204;
  unexpected InviteUsersResultUnexpected;
  other InviteUsersResultOther;
  future InviteUsersResultFuture;
  dataOrThrow: void;
}

// POST /attachments
mutation attach: AttachOperation -> AttachResult {
  required AttachRequest body; // multipart/form-data
  /// attached
  204 AttachResult204;
  unexpected AttachResultUnexpected;
  other AttachResultOther;
  future AttachResultFuture;
  dataOrThrow: void;
}

// POST /scans
mutation scan: ScanOperation -> ScanResult {
  required ScanRequest? body; // multipart/form-data
  /// scanned
  204 ScanResult204;
  unexpected ScanResultUnexpected;
  other ScanResultOther;
  future ScanResultFuture;
  dataOrThrow: void;
}

// POST /files
mutation upload: UploadOperation -> UploadResult {
  required UploadRequest body; // multipart/form-data
  /// uploaded
  204 UploadResult204;
  unexpected UploadResultUnexpected;
  other UploadResultOther;
  future UploadResultFuture;
  dataOrThrow: void;
}
