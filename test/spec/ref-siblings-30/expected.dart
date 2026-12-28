class Base implements Either {
  String? id;
}

typedef Ext = Base;

/// readOnly next to $ref is ignored too: base is sent and returned.
class Holder {
  Base? base;
  Base? both;
  Base? old;
  String? stamp;
}

/// readOnly next to $ref is ignored too: base is sent and returned.
class HolderInput {
  Base? base;
  Base? both;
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

sealed class NeedsA { // oneOf, or null
  NeedsAObject1,
  NeedsAList(List<Object?>),
  NeedsAString(String),
  NeedsANum(num),
  NeedsABool(bool),
}

class NeedsAObject1 implements NeedsA {
  required Object? a;
}

sealed class NeedsB { // oneOf, or null
  NeedsBObject1,
  NeedsBList(List<Object?>),
  NeedsBString(String),
  NeedsBNum(num),
  NeedsBBool(bool),
}

class NeedsBObject1 implements NeedsB {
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

sealed class Keyed { // oneOf, or null
  KeyedObject1,
  KeyedList(List<Object?>),
  KeyedString(String),
  KeyedNum(num),
  KeyedBool(bool),
}

class KeyedObject1 implements Keyed {
  required Object? id;
}

/// null passes a member that is a $ref to a schema without type, whatever type is next to it.
class MaybeKeyed { // or null
  required Object? id;
}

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

/// A list of types, an error in a 3.0 Schema Object, is ignored next to a $ref.
class TypeList {
  Name? name;
}

/// 3.0 has no $dynamicRef: it is not resolved.
enum Color {
  red('red'),
  blue('blue'),
}

typedef Shade = Color;

// POST /holders
mutation postHolders: PostHoldersOperation -> PostHoldersResult {
  HolderInput? body; // application/json
  /// Holder is sent: its write view leaves out stamp, not base or both.
  204 PostHoldersResult204;
  unexpected PostHoldersResultUnexpected;
  other PostHoldersResultOther;
  future PostHoldersResultFuture;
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
  future PostFilesResultFuture;
  dataOrThrow: void;
}
