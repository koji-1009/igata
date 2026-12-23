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

class Item {
  List<String>? tags;
  Item? first;
  Item? last;
  Item? best;
}

class Artist {
  List<String>? tags;
  String? name;
  Album? first;
  Album? last;
  Album? best;
}

class Album {
  List<String>? tags;
  String? title;
  Track? first;
  Track? last;
  Track? best;
}

class Track {
  List<String>? tags;
  int? seconds;
  Cover? first;
  Cover? last;
  Cover? best;
}

class Cover {
  List<String>? tags;
  int? year;
  Artist? first;
  Artist? last;
  Artist? best;
}

/// Item says no more of an artist, nor of what it refers to, than they do.
typedef ArtistItem = Artist;
