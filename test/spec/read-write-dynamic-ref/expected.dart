/// id is readOnly through $dynamicRef: it is not sent.
class Holder {
  required Id id;
  MemberRequired? member;
  Thing? thing;
}

typedef Id = String;

/// required next to allOf does not bring back what a member's $dynamicRef target leaves out.
class MemberRequired {
  required String id;
  required String name;
}

class Base {
  required String id;
  required String name;
}

/// A property another member leaves out is out of a member's $dynamicRef target too, which is then written out.
typedef Thing = Base;

/// id is readOnly through $dynamicRef: it is not sent.
class HolderInput {
  MemberRequiredInput? member;
  ThingInput? thing;
}

/// required next to allOf does not bring back what a member's $dynamicRef target leaves out.
class MemberRequiredInput {
  required String name;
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
  dataOrThrow: void;
}
