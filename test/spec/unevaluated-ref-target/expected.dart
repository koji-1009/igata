class Base {
  String? a;
  Map<String, String> additionalProperties;
}

/// Base's additionalProperties evaluates every key, so unevaluatedProperties leaves none: c is admitted.
class Extended {
  String? a;
  required String c;
  Map<String, String> additionalProperties;
}

/// The same with the $ref beside the keyword.
class Beside {
  String? a;
  required String c;
  Map<String, String> additionalProperties;
}

typedef Pair = List<Object?>;

/// Pair's prefixItems evaluate the first two items; no others are admitted, and those differ by position, so `List<Object?>`, with a note.
typedef AtMostPair = List<Object?>;

class Named {
  String? name;
}

class Owned {
  String? owner;
  String? name;
}

class Dated {
  String? date;
  String? name;
}

/// Both members reach Named, which evaluates name.
class Entry {
  String? owner;
  required String name;
  String? date;
  closed;
}

typedef Strings = List<String>;

/// Strings' items evaluate every item: unevaluatedItems leaves none.
typedef AnyStrings = Strings;

class Point {
  required num x;
  required num y;
}

/// Min items: `2`
typedef PointPair = List<Object?>;

class Segment(Point item1, Point item2);
