class Zebra {
  required String z;
  String? m;
  required String a;
}

enum Apple {
  z('z'),
  a('a'),
  m('m'),
}

// GET /z
query getZ: GetZOperation -> GetZResult {
  /// ok
  200 GetZResult200;
  unexpected GetZResultUnexpected;
  other GetZResultOther;
  future GetZResultFuture;
  dataOrThrow: void;
}

// GET /a
query getA: GetAOperation -> GetAResult {
  /// ok
  200 GetAResult200;
  unexpected GetAResultUnexpected;
  other GetAResultOther;
  future GetAResultFuture;
  dataOrThrow: void;
}
