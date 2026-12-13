class Base {
  String? a;
}

/// A $dynamicRef that reaches no $dynamicAnchor is a $ref: Base evaluates a.
class Beside {
  required String a;
  closed;
}

/// The same in an allOf member.
class Member {
  required String a;
  closed;
}

/// The member names no key Base names; the schema it is a member of names a, through $dynamicRef.
class Around {
  String? b;
  closed;
}

/// The if / then evaluates a, which Base evaluates anyway through $dynamicRef: which keys are left does not depend on it. It is ignored, with a warning; unevaluatedProperties closes the object.
class IfBeside {
  String? a;
  closed;
}

typedef Tags = List<Object?>;

/// Tags' prefixItems evaluate the first item; no others are admitted.
typedef AtMostOne = List<String>;

/// The items after the first are numbers: they differ by position from it, so `List<Object?>`, with a note.
typedef ThenNumbers = List<Object?>;

class Item {
  String? id;
}

/// From the document the item anchor is Item's, which does not evaluate label.
class Box {
  String? id;
  required num label;
  Map<String, num> additionalProperties;
}

/// Reached through this resource, the item anchor is its own, which evaluates label.
class LabeledBox {
  String? id;
  required String label;
  Map<String, num> additionalProperties;
}
