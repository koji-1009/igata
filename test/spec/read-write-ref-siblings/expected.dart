class Item {
  required String id;
  String? name;
}

/// A readOnly key the group names stays out when sending, though the member has keywords beside its $ref.
class Member {
  required String id;
  required String name;
}

/// A readOnly key the group names stays out when sending, though the member has keywords beside its $ref.
class MemberInput {
  required String name;
}

/// So does one the keywords beside the $ref name.
typedef Beside = Item;

/// So does one the keywords beside the $ref name.
class BesideInput {
  String? name;
}
