class Base implements Either {
  String? id;
}

/// In 3.0, keywords next to $ref are ignored.
typedef Ext = Base;

/// readOnly next to $ref is ignored too: base is sent and returned.
class Holder {
  Base? base;
  Base? both;
  /// description next to $ref is read; deprecated is not.
  Base? old;
  String? stamp;
}

/// readOnly next to $ref is ignored too: base is sent and returned.
class HolderInput {
  Base? base;
  Base? both;
  /// description next to $ref is read; deprecated is not.
  Base? old;
}

/// Without $ref, an ignored keyword is reported.
typedef Negated = Object?;

typedef Old = Base;

typedef Name = String;

typedef Upload = Name;

/// Nor is required next to a $ref in a member: the closed object admits Base.
class Closed {
  String? id;
  closed;
}

class Tagged implements Either, EitherByName {
  String? tag;
}

/// Nor is additionalProperties next to a $ref: no member is closed.
sealed class Either { // oneOf
  Base,
  Tagged,
}

typedef ClosedBase = Base;

/// Nor in the schema a member's $ref reaches: ClosedBase is Base.
sealed class EitherByName { // oneOf
  EitherByNameClosedBase(ClosedBase),
  Tagged,
}

typedef Anything = Object?;

class NeedsA {
  required Object? a;
}

class NeedsB {
  required Anything b;
}

/// Both members only require keys, whatever is next to their $refs, so each lacks the other's.
sealed class OneKey { // oneOf
  OneKeyObject1,
  OneKeyObject2,
}

class OneKeyObject1 implements OneKey {
  required Object? a;
  absent 'b';
}

class OneKeyObject2 implements OneKey {
  required Anything b;
  absent 'a';
}

class Keyed {
  required Object? id;
}

/// null passes a member that is a $ref to a schema without type, whatever type is next to it.
typedef MaybeKeyed = Keyed?;

/// Nor does type next to it keep the arrays of a member that requires a key the closed object forbids.
typedef ClosedKeyed = Null;

/// In a not, the keywords next to a $ref are ignored too, and their $refs not resolved: it leaves what the target leaves.
sealed class NotBase { // oneOf, or null
  NotBaseObject1,
  NotBaseList(List<Object?>),
  NotBaseString(String),
  NotBaseNum(num),
  NotBaseBool(bool),
}

class NotBaseObject1 implements NotBase {
  required NotBaseObject1Id? id;
}

sealed class NotBaseObject1Id { // oneOf
  NotBaseObject1IdMap(Map<String, Object?>),
  NotBaseObject1IdList(List<Object?>),
  NotBaseObject1IdNum(num),
  NotBaseObject1IdBool(bool),
}

// POST /holders
mutation postHolders: PostHoldersOperation -> PostHoldersResult {
  HolderInput? body; // application/json
  /// Holder is sent: its write view leaves out stamp, not base or both.
  204 PostHoldersResult204;
  unexpected PostHoldersResultUnexpected;
  other PostHoldersResultOther;
  dataOrThrow: void;
}

// POST /files
mutation postFiles: PostFilesOperation -> PostFilesResult {
  Upload? body; // */*
  String? contentType; // default: application/json
  /// Upload is no bytes: format next to its $ref is ignored.
  204 PostFilesResult204;
  unexpected PostFilesResultUnexpected;
  other PostFilesResultOther;
  dataOrThrow: void;
}
