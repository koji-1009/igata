/// Its unevaluatedProperties is ignored, but evaluates every key all the same.
class Address implements AddressOrBill {
  String? country;
  IgataOmittable<Object?> zip;
}

/// So no key is left to one around it.
typedef Closed = Address;

/// Nor beside properties.
class Named {
  String? name;
  String? country;
  IgataOmittable<Object?> zip;
}

/// One that admits every value keeps the keys.
class Kept {
  String? country;
  Map<String, Object?> additionalProperties;
}

/// So where the one inside has no type, and depends on dependentSchemas.
sealed class Dependent { // anyOf
  DependentObject1,
  DependentObject2,
}

class DependentObject1 implements Dependent {
  String? id;
  absent 'x';
}

class DependentObject2 implements Dependent {
  String? id;
  String? y;
}

class Bill implements AddressOrBill {
  required String iban;
}

/// What is left to one around an anyOf depends on whether Address matches: Bill is not closed, as an Address has no iban.
sealed class AddressOrBill { // anyOf
  Address,
  Bill,
}

sealed class Plan { // oneOf
  PlanObject1,
  PlanObject2,
}

class PlanObject1 implements Plan {
  String get k => 'a';
  String? x;
}

class PlanObject2 implements Plan {
  String get k => 'b';
  String? y;
}

/// Ignored for its anyOf, it leaves the type as it is without it.
sealed class PlanWith { // anyOf
  PlanWithObject1,
  PlanWithObject2,
  PlanWithObject3,
  PlanWithObject4,
}

class PlanWithObject1 implements PlanWith {
  String get k => 'a';
  String? x;
  String? p;
}

class PlanWithObject2 implements PlanWith {
  String get k => 'a';
  String? x;
  String? r;
}

class PlanWithObject3 implements PlanWith {
  String get k => 'b';
  String? y;
  String? p;
}

class PlanWithObject4 implements PlanWith {
  String get k => 'b';
  String? y;
  String? r;
}
