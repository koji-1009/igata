/// Only then declares the zip of the address, at any depth: a field of its class.
class Order {
  String? country;
  OrderAddress? address;
}

class OrderAddress {
  String? city;
  OrderAddressGeo? geo;
  /// Five digits.
  IgataOmittable<Object?> zip;
}

class OrderAddressGeo {
  num? lat;
  IgataOmittable<Object?> lng;
}

class Place {
  String? city;
}

/// The property is a reference: a class of its own, with the field.
class OfRef {
  String? country;
  OfRefPlace? place;
}

class OfRefPlace {
  String? city;
  IgataOmittable<Object?> zip;
}

/// Its inline members are its own.
sealed class Contact { // oneOf
  ContactMail,
  ContactPhone,
}

/// Mail
class ContactMail implements Contact {
  required String mail;
}

/// Phone
class ContactPhone implements Contact {
  required String phone;
}

/// Each class of a union has the field.
class OfUnion {
  String? country;
  OfUnionContact? contact;
}

sealed class OfUnionContact { // oneOf
  OfUnionContactMail,
  OfUnionContactPhone,
}

/// Mail
class OfUnionContactMail implements OfUnionContact {
  required String mail;
  IgataOmittable<Object?> zip;
}

/// Phone
class OfUnionContactPhone implements OfUnionContact {
  required String phone;
  IgataOmittable<Object?> zip;
}

/// A field its target has adds nothing.
typedef SameOfRef = OfRef;

/// Keys the property's schema has add nothing.
class Known {
  String? country;
  Place? place;
}

class Trip {
  String? country;
  Place? place;
}

/// Beside a reference whose property's class drops the key.
class BesideRef {
  String? country;
  BesideRefPlace? place;
}

class BesideRefPlace {
  String? city;
  IgataOmittable<Object?> zip;
}

/// Beside one whose property's class has it.
typedef KnownBesideRef = Trip;

/// A closed class, whose place is open.
class Closed {
  String? country;
  ClosedPlace? place;
  closed;
}

class ClosedPlace {
  String? city;
  IgataOmittable<Object?> zip;
}

/// A map holds the key.
class Held {
  String? country;
  Map<String, String>? labels;
}

/// A schema that reaches itself.
class Tree {
  String? kind;
  Tree? child;
}
