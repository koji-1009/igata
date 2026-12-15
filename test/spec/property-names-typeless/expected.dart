/// Without type, propertyNames asks only of objects: an object of the keys it lists, or a value of another kind.
sealed class Listed { // oneOf, or null
  ListedObject1,
  ListedList(List<Object?>),
  ListedString(String),
  ListedNum(num),
  ListedBool(bool),
}

class ListedObject1 implements Listed {
  IgataOmittable<Object?> a;
  IgataOmittable<Object?> b;
  closed;
}

/// A pattern, by which no Dart map is keyed, leaves a value of any kind.
typedef Prefixed = Object?;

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
sealed class Sibling { // oneOf, or null
  SiblingObject1,
  SiblingList(List<Object?>),
  SiblingString(String),
  SiblingNum(num),
  SiblingBool(bool),
}

class SiblingObject1 implements Sibling {
  IgataOmittable<Object?> a;
  closed;
}

/// And a key an anyOf member of the object names.
sealed class BesideUnion { // anyOf, or null
  BesideUnionObject1,
  BesideUnionList(List<Object?>),
  BesideUnionString(String),
  BesideUnionNum(num),
  BesideUnionBool(bool),
}

class BesideUnionObject1 implements BesideUnion {
  IgataOmittable<Object?> a;
  closed;
}

/// null, which type admits, passes it.
class OrNull { // or null
  IgataOmittable<Object?> a;
  closed;
}

/// The object's own propertyNames leaves out a key its members name but it does not list.
class OfMember {
  IgataOmittable<Object?> a;
  closed;
}

/// So does a key then names.
class InThen {
  IgataOmittable<Object?> a;
  closed;
}

/// And a key a dependent schema names.
class InDependent {
  IgataOmittable<Object?> a;
  closed;
}

/// And a key a member of a member names.
class InNestedMember {
  IgataOmittable<Object?> a;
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
  IgataOmittable<OwnPropertyX?> x;
}

sealed class OwnPropertyX { // oneOf
  OwnPropertyXObject1,
  OwnPropertyXList(List<Object?>),
  OwnPropertyXString(String),
  OwnPropertyXNum(num),
  OwnPropertyXBool(bool),
}

class OwnPropertyXObject1 implements OwnPropertyX {
  IgataOmittable<Object?> a;
  closed;
}
