/// id is readOnly through $dynamicRef: it is not sent.
class Holder {
  Id? id;
  MemberRequired? member;
  Thing? thing;
}

typedef Id = String;

/// In 3.1, required next to allOf keeps what a member's $dynamicRef target marks readOnly: it is sent.
class MemberRequired {
  required String id;
  required String name;
}

class Base {
  String? id;
  required String name;
}

/// A property another member leaves out is out of a member's $dynamicRef target too, which is then written out.
typedef Thing = Base;

/// id is readOnly through $dynamicRef: it is not sent.
class HolderInput {
  MemberRequired? member;
  ThingInput? thing;
}

/// A property another member leaves out is out of a member's $dynamicRef target too, which is then written out.
class ThingInput {
  required String name;
}

class User {
  String? id;
  String? name;
}

class UserInput {
  String? name;
}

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
