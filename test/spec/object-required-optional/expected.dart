class User {
  required int id;
  String? name;
  UserAddress? address;
  /// Any value, as when no property schema is given.
  required Object? anything;
  IgataOmittable<Object?> extra;
  required Object? missing;
}

class UserAddress {
  required String city;
  String? zip;
}
