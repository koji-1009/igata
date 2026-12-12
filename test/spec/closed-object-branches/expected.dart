/// additionalProperties sees only the properties next to it, so a closed object admits no key then names.
class InThen {
  String? a;
  closed;
}

/// Nor one else names.
class InElse {
  String? a;
  closed;
}

/// Nor one a dependent schema names.
class InDependent {
  String? a;
  closed;
}

/// Nor one a member of a member names.
class InNestedMember {
  String? a;
  closed;
}

/// A closed oneOf member admits no key another member names, in an allOf member of it too.
sealed class AmongMembers { // oneOf
  AmongMembersObject1,
  AmongMembersObject2,
}

class AmongMembersObject1 implements AmongMembers {
  String? a;
  closed;
}

class AmongMembersObject2 implements AmongMembers {
  required String b;
}

typedef Base = Map<String, Object?>;

/// A closed member met with a reference keeps the keys it declares.
sealed class ClosedIntersection { // oneOf
  ClosedIntersectionObject1,
  ClosedIntersectionObject2,
}

class ClosedIntersectionObject1 implements ClosedIntersection {
  String? a;
  closed;
}

class ClosedIntersectionObject2 implements ClosedIntersection {
  String? a;
  required String b;
}
