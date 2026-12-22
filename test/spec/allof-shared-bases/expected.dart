class Resource {
  required String id;
}

class Named {
  String? name;
}

/// Each place says more than Resource and Named, its bases, do, which is seen in no more time for the places it refers to, however they refer to each other.
class Country {
  required String id;
  String? name;
  List<Region>? regions;
}

class Region {
  required String id;
  String? name;
  Country? country;
  List<City>? cities;
}

class City {
  required String id;
  String? name;
  Region? region;
  List<District>? districts;
}

class District {
  required String id;
  String? name;
  City? city;
  List<Street>? streets;
}

class Street {
  required String id;
  String? name;
  District? district;
  List<Building>? buildings;
}

class Building {
  required String id;
  String? name;
  Street? street;
}
