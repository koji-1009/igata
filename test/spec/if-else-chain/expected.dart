/// Which keys are required depends on the country: the if in an else is read with the values of that else.
sealed class Address { // anyOf
  AddressObject1,
  AddressObject2,
}

class AddressObject1 implements Address {
  AddressObject1Country? country;
  required String state;
  String? postcode;
}

enum AddressObject1Country {
  us('US'),
}

sealed class AddressObject2 implements Address { // anyOf
  AddressObject2Object1,
  AddressObject2Object2,
}

class AddressObject2Object1 implements AddressObject2 {
  AddressObject2Object1Country? country;
  String? state;
  required String postcode;
}

enum AddressObject2Object1Country {
  at('AT'),
}

class AddressObject2Object2 implements AddressObject2 {
  required String country;
  required String state;
  required String postcode;
}

/// Seen in no more time for each country, however many the else of another has.
class Served {
  required ServedCountry country;
}

enum ServedCountry {
  nz('NZ'),
  sg('SG'),
}

class Located {
  required String country;
}

class Stated {
  required String country;
  required String state;
}

class Coded {
  required String country;
  required String postcode;
}
