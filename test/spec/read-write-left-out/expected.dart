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

/// In 3.1 readOnly is an annotation: a property the object requires is sent too, so the views do not differ.
typedef Thing = Base;

/// So is one required next to $ref.
class ViaRefSibling {
  required String id;
  required String name;
}

/// And one a member has next to its $ref, required next to allOf.
class MemberSiblings {
  required String id;
  required String name;
}

/// An anyOf member that requires it sends it; the other leaves it out.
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

/// So does a oneOf member; the other leaves it out, so there is a declaration for each view, here alike, as the oneOf keeps id out of the other member's objects.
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
  Thing? thing;
  ViaRefSibling? sibling;
  MemberSiblings? member;
  AnyOfRequiredInput? either;
  OtherInput? other;
  OneOfRequiredInput? one;
}

/// An anyOf member that requires it sends it; the other leaves it out.
sealed class AnyOfRequiredInput { // anyOf
  AnyOfRequiredInputObject1,
  AnyOfRequiredInputObject2,
}

class AnyOfRequiredInputObject1 implements AnyOfRequiredInput {
  required String id;
  String? name;
}

class AnyOfRequiredInputObject2 implements AnyOfRequiredInput {
  required String name;
}

class Named {
  String? name;
}

/// A referenced member without the key stays a reference.
typedef OtherInput = Named;

/// So does a oneOf member; the other leaves it out, so there is a declaration for each view, here alike, as the oneOf keeps id out of the other member's objects.
sealed class OneOfRequiredInput { // oneOf
  OneOfRequiredInputObject1,
  OneOfRequiredInputObject2,
}

class OneOfRequiredInputObject1 implements OneOfRequiredInput {
  required String id;
  absent 'name';
}

class OneOfRequiredInputObject2 implements OneOfRequiredInput {
  required String name;
  absent 'id';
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
