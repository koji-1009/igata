class Named {
  String? name;
}

class Dated {
  String? date;
}

class Owned {
  String? owner;
}

/// Max length: `8`
typedef Code = String;

/// Min length: `1`
typedef Label = String;

typedef Count = int;

/// A reference to whole numbers met with a string: Never.
typedef CountAndString = Never;

/// An anyOf member that is an allOf of references meets the reference next to it: a class of their properties.
class MembersOfIntersections {
  String? owner;
  String? name;
  String? date;
}

class MapOfValue {
  String? owner;
  String? name;
}

/// References are read for their kinds in map values too.
typedef MapOf = Map<String, MapOfValue>;

class KeyedMapValue {
  String? owner;
  String? name;
}

/// And in those keyed by a pattern.
typedef KeyedMap = Map<String, KeyedMapValue>;

/// And in tuples.
///
/// Min items: `1`
/// Max items: `1`
class OnePair(OnePairItem1 item1);

class OnePairItem1 {
  String? owner;
  String? name;
}

/// An open one whose rest is any value is `List<Object?>`.
///
/// Min items: `1`
typedef PairThenAny = List<Object?>;

/// Members that can be strings or arrays meet a string: they have strings in common.
typedef StringsAmongArrays = String;

/// No value is both a string and an array, whatever the members between them allow: Never.
typedef StringAndArray = Never;

class PostOwnedRequest {
  String? owner;
  String? name;
}

// POST /owned
mutation postOwned: PostOwnedOperation -> PostOwnedResult {
  PostOwnedRequest? body; // application/json
  /// ok
  204 PostOwnedResult204;
  unexpected PostOwnedResultUnexpected;
  other PostOwnedResultOther;
  future PostOwnedResultFuture;
  dataOrThrow: void;
}
