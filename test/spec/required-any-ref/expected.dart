typedef Anything = Object?;

typedef Alias = Anything;

typedef Name = String;

class Box {
  required Anything a;
  required Alias b;
  required Name c;
  required Anything n;
  required Anything both;
  IgataOmittable<Anything> d;
}

class Narrowed {
  required String a;
}

class List2Item {
  required Anything a;
}

typedef List2 = List<List2Item>;

class PairItem1 {
  required Anything a;
}

typedef Pair = List<PairItem1>;

typedef Rows = List<Object?>;

typedef Extensions = Map<String, Object?>;

class OnlyExtensionsValue {
  required Anything a;
}

typedef OnlyExtensions = Map<String, OnlyExtensionsValue>;

class PostBoxesRequest {
  required Anything a;
}

// POST /boxes
mutation postBoxes: PostBoxesOperation -> PostBoxesResult {
  required PostBoxesRequest body; // application/json
  /// ok
  200 PostBoxesResult200: Anything (application/json);
  unexpected PostBoxesResultUnexpected;
  other PostBoxesResultOther;
  future PostBoxesResultFuture;
  dataOrThrow: Anything;
  dataOrNull: Anything;
}
