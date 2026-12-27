/// Min items: `2`
class Tuple(String item1, int item2);

/// Min items: `2`
class Tuple2(String item1, int item2);

typedef TupleBoth = Tuple;

sealed class Mixed { // oneOf
  MixedString,
  MixedInt(int),
}

enum MixedString implements Mixed {
  a('a'),
  b('b'),
}

sealed class Mixed2 { // oneOf
  Mixed2String,
  Mixed2Int(int),
}

enum Mixed2String implements Mixed2 {
  a('a'),
  b('b'),
}

typedef MixedBoth = Mixed;

enum Odd {
  aB('a b'),
  aB2('a_b'),
}

enum Wide {
  aB('a_b'),
  aB2('a b'),
  c('c'),
}

typedef OddBoth = Odd;

enum OddBytes {
  aB('a_b'),
  aB2('a b'),
}

class Product {
  String? name;
  Category? category;
}

class Category {
  Category? parent;
  num? rank;
}

class ProductBody {
  String? name;
  CategoryBody? category;
}

class CategoryBody {
  CategoryBody? parent;
  int? rank;
}

class Pound {
  Pet? first;
  List<Owner>? all;
}

class Pet {
  List<String>? tags;
  OwnerBody? owner;
}

class Owner {
  List<String>? tags;
  Pet? favorite;
}

typedef OwnerBody = Owner;

typedef KennelBody = Pound;

class Kennel {
  Pet? first;
  List<Object?>? all;
}

typedef PetBody = Pet;

class Song {
  List<String>? tags;
  BandBody? band;
  MixBody? mix;
}

class Band {
  List<String>? tags;
  Song? hit;
}

typedef BandBody = Band;

class Songs {
  List<Song>? all;
}

/// Is Songs, not Mix, as SongBody is Song.
typedef MixBody = Songs;

/// Reaches BandBody, which is Band only where this is Song.
typedef SongBody = Song;

class Mix {
  List<Object?>? all;
}
