/// Without type, propertyNames asks what it lists of objects, and says the value is one.
class Listed {
  Omittable<Object?> a;
  Omittable<Object?> b;
  closed;
}

/// So does a pattern, which is ignored, with a warning.
typedef Prefixed = Map<String, Object?>;

/// A member's propertyNames leaves out a key the object around it names but it does not list.
class Member {
  String? a;
  closed;
}

/// Or does not match.
class MemberPattern {
  String? xA; // 'x-a'
  absent 'b';
}

/// A key the member declares and does not match is left out once.
class DeclaredOutside {
  Map<String, Object?> additionalProperties;
  absent 'b';
}

/// A key it leaves out that the object requires admits no object.
typedef RequiredOutside = Never;

/// A member's propertyNames leaves out a key another member names too.
class Sibling {
  Omittable<Object?> a;
  closed;
}

/// And a key an anyOf member of the object names.
class BesideUnion {
  Omittable<Object?> a;
  closed;
}

/// null, which type admits, passes it.
class OrNull { // or null
  Omittable<Object?> a;
  closed;
}

/// The object's own propertyNames leaves out a key its members name but it does not list.
class OfMember {
  Omittable<Object?> a;
  closed;
}

/// So does a key then names.
class InThen {
  Omittable<Object?> a;
  closed;
}

/// And a key a dependent schema names.
class InDependent {
  Omittable<Object?> a;
  closed;
}

/// And a key a member of a member names.
class InNestedMember {
  Omittable<Object?> a;
  closed;
}

class Pair {
  String? a;
  String? b;
}

/// So does a key its $ref target names.
class OfTarget {
  String? a;
  closed;
}

/// A property's schema is another value: the keys around it are not its own.
class OwnProperty {
  String? b;
  OwnPropertyX? x;
}

class OwnPropertyX {
  Omittable<Object?> a;
  closed;
}
