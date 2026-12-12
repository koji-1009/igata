class Holder {
  Thing? thing;
  ViaRefSibling? sibling;
  MemberSiblings? member;
  AnyOfRequired? either;
  Other? other;
  OneOfRequired? one;
}

class Base {
  required String id;
  required String name;
}

/// A property another member leaves out is out of a referenced member too, which is then written out.
typedef Thing = Base;

/// required next to $ref does not bring back what the target leaves out.
class ViaRefSibling {
  required String id;
  required String name;
}

/// Nor what a member leaves out next to its $ref.
class MemberSiblings {
  required String id;
  required String name;
}

/// Nor an anyOf member's required.
sealed class AnyOfRequired { // anyOf
  AnyOfRequiredObject1,
  AnyOfRequiredObject2,
}

class AnyOfRequiredObject1 implements AnyOfRequired {
  required String id;
  String? name;
}

class AnyOfRequiredObject2 implements AnyOfRequired {
  String? id;
  required String name;
}

/// A referenced member without the key stays a reference.
class Other {
  String? name;
  String? id;
}

/// Nor a oneOf member's: what is sent, the member that requires id requires nothing, so it admits every object, and one with name matches both.
sealed class OneOfRequired { // oneOf
  OneOfRequiredObject1,
  OneOfRequiredObject2,
}

class OneOfRequiredObject1 implements OneOfRequired {
  required String id;
  absent 'name';
}

class OneOfRequiredObject2 implements OneOfRequired {
  required String name;
  absent 'id';
}

class HolderInput {
  ThingInput? thing;
  ViaRefSiblingInput? sibling;
  MemberSiblingsInput? member;
  AnyOfRequiredInput? either;
  OtherInput? other;
  OneOfRequiredInput? one;
}

/// A property another member leaves out is out of a referenced member too, which is then written out.
class ThingInput {
  required String name;
}

/// required next to $ref does not bring back what the target leaves out.
class ViaRefSiblingInput {
  required String name;
}

/// Nor what a member leaves out next to its $ref.
class MemberSiblingsInput {
  required String name;
}

/// Nor an anyOf member's required.
class AnyOfRequiredInput {
  String? name;
}

class Named {
  String? name;
}

/// A referenced member without the key stays a reference.
typedef OtherInput = Named;

/// Nor a oneOf member's: what is sent, the member that requires id requires nothing, so it admits every object, and one with name matches both.
class OneOfRequiredInput {
  Map<String, Object?> additionalProperties;
  absent 'name';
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
