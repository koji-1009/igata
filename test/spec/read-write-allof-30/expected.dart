class RO {
  String? x;
}

class Holder {
  /// Wrapped to add a description.
  RO? owner;
  String? note;
}

class HolderInput {
  String? note;
}

/// required next to allOf does not bring back a readOnly property when sending.
class Derived {
  required String id;
  required String name;
}

/// required next to allOf does not bring back a readOnly property when sending.
class DerivedInput {
  required String name;
}

class Stamped {
  String? stamp;
}

typedef StampedInput = Map<String, Object?>;

/// Every allOf member counts, a $ref after an inline schema too.
class Mixed {
  required String name;
  required String stamp;
}

/// Every allOf member counts, a $ref after an inline schema too.
class MixedInput {
  required String name;
}

typedef StampedBase = Stamped;

typedef StampedBaseInput = StampedInput;

/// required in another member does not bring back what a referenced member leaves out, through its own allOf too.
class RequiredInMember {
  required String stamp;
}

/// required in another member does not bring back what a referenced member leaves out, through its own allOf too.
typedef RequiredInMemberInput = StampedBaseInput;

/// Nor required in a member's allOf.
class RequiredInNestedMember {
  required String stamp;
}

/// Nor required in a member's allOf.
typedef RequiredInNestedMemberInput = StampedBaseInput;
