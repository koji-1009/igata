/// A key propertyNames lists that nothing declares has the value additionalProperties gives it.
class Listed {
  String? a;
  String? b;
  closed;
}

/// Without additionalProperties, it has any value.
class ListedOpen {
  IgataOmittable<Object?> a;
  IgataOmittable<Object?> b;
  closed;
}

/// A key it lists that a not rules out is absent.
class ListedNot {
  IgataOmittable<Object?> a;
  absent 'b';
  closed;
}

/// A declared property it does not list is not there, and a listed one patternProperties matches has its type.
class ListedDeclared {
  String? a;
  int? c;
  closed;
}

/// A required key it does not list admits nothing.
typedef RequiredOther = Never;

/// Names its own not leaves out are no keys.
typedef ListedAndNot = Map<String, Never>;

/// propertyNames of any string but some makes those keys none.
class NamesLeftOut {
  Map<String, String> additionalProperties;
  absent 'id';
  absent 'type';
}

/// A property it leaves out is none too, with type string beside not.
class NameLeftOut {
  String? name;
  absent 'id';
}

/// A not of more than values is read as any propertyNames is.
typedef NamesAndMore = Map<String, String>;

/// One required admits no object.
typedef RequiredLeftOut = Never;

/// Properties are fields and the other keys additionalProperties' map; propertyNames is ignored, with a warning.
class Prefixed {
  int? xId; // 'x-id'
  Map<String, String> additionalProperties;
}

/// A pattern of fixed text lists the keys too, which closes the object: a class with each alone.
///
/// Max properties: `1`
sealed class AtMostOne { // anyOf
  AtMostOneObject1,
  AtMostOneObject2,
}

class AtMostOneObject1 implements AtMostOne {
  String? a;
  absent 'b';
  closed;
}

class AtMostOneObject2 implements AtMostOne {
  String? b;
  absent 'a';
  closed;
}

class UnionNames {
  String? a;
  String? b;
  String? c;
  closed;
}

class OneOfNames {
  String? a;
  String? c;
  closed;
}
