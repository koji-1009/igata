/// A property whose $ref reaches readOnly through a $ref inside another file, resolved against that file, is left out of what is sent.
class A {
  required X id;
  required String name;
}

typedef Y = String;

typedef X = Y;

/// A property whose $ref reaches readOnly through a $ref inside another file, resolved against that file, is left out of what is sent.
class AInput {
  required String name;
}

/// So is one of a member there, whatever requires it.
class B {
  required String stamp;
}

typedef StampedInput = Map<String, Object?>;

typedef BaseInput = StampedInput;

/// So is one of a member there, whatever requires it.
typedef BInput = BaseInput;
