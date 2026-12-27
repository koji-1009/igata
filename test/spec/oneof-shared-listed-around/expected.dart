/// A oneOf in an allOf member: 1 is of number and of integer.
enum InAllOf {
  $1_5(1.5),
}

/// a and 1 are of both members.
enum Lengths {
  b('b'),
}

/// A oneOf in then: a is of both members.
enum InThen {
  bbbb('bbbb'),
  $1(1),
}

typedef Size = String;

/// A oneOf in the target of a $ref.
enum ByRef {
  bbbb('bbbb'),
}

/// So where the property is stated in two schemas.
class InProperty {
  InPropertyV? v;
}

enum InPropertyV {
  bbbb('bbbb'),
}

/// No value listed is of one member alone.
typedef NoneLeft = Never;
