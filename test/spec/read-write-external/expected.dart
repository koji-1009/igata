/// A property whose $ref reaches readOnly through a $ref inside another file, resolved against that file, is left out of what is sent.
class A {
  X? id;
  required String name;
}

typedef Y = String;

typedef X = Y;

/// A property whose $ref reaches readOnly through a $ref inside another file, resolved against that file, is left out of what is sent.
class AInput {
  required String name;
}

class Stamped {
  String? stamp;
}

typedef Base = Stamped;

/// So is one of a member there.
typedef B = Base;

typedef StampedInput = Map<String, Object?>;

typedef BaseInput = StampedInput;

/// So is one of a member there.
typedef BInput = BaseInput;
