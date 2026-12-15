/// id is readOnly through a $ref that resolves against its target's own $id: it is not sent.
class Holder {
  IdHolder? id;
  MemberRequired? member;
  Thing? thing;
}

typedef IdInner = String;

typedef IdHolder = IdInner;

/// In 3.1, required next to allOf keeps what the member's target marks readOnly through its own $ref: it is sent.
class MemberRequired {
  required String id;
  required String name;
}

class BaseInner {
  String? id;
  required String name;
}

typedef BaseHolder = BaseInner;

/// A property another member leaves out is out of what the member's target reaches through its own $ref, which is then written out.
typedef Thing = BaseHolder;

/// id is readOnly through a $ref that resolves against its target's own $id: it is not sent.
class HolderInput {
  MemberRequired? member;
  ThingInput? thing;
}

/// A property another member leaves out is out of what the member's target reaches through its own $ref, which is then written out.
class ThingInput {
  required String name;
}

class UserInner {
  String? id;
  String? name;
}

class UserInnerInput {
  String? name;
}

typedef UserHolder = UserInner;

typedef UserHolderInput = UserInnerInput;

// POST /things
mutation postThings: PostThingsOperation -> PostThingsResult {
  required HolderInput body; // application/json
  /// done
  204 PostThingsResult204;
  unexpected PostThingsResultUnexpected;
  other PostThingsResultOther;
  future PostThingsResultFuture;
  dataOrThrow: void;
}
