class Pet {
  required String name;
  String? tag;
}

typedef Amount = num;

typedef Text = String;

typedef Words = List<String>;

typedef Described = Pet;

typedef Double = double;

typedef Binary = Text;

class NoSecret {
  required String name;
  String? tag;
  absent 'secret';
}

/// Max properties: `1`
class Counted {
  required String name;
  absent 'tag';
  closed;
}

/// Min properties: `1`
typedef CountedLoose = Pet;

class Extra {
  required String name;
  String? tag;
  Map<String, String> additionalProperties;
}

typedef Kinded = Pet;

typedef WithX = Words;

typedef NoIntegers = Words;

enum Pairs {
  value1(<Object?>['a', 1]),
  value2(<Object?>['b', 2]),
}

typedef LongPairs = Never;

typedef ShortPairs = Never;

typedef TypedPairs = Pairs;

typedef BoundPairs = Pairs;

class Node {
  Node? next;
  String? v;
}

typedef Wrapped = Node;

class Linked {
  Linked? next;
  String? v;
}

class Shaped {
  Shaped? next;
}

typedef Joined = Linked;

class UploadRequest {
  IgataBinaryContent? file;
}

// POST /upload
mutation upload: UploadOperation -> UploadResult {
  required UploadRequest body; // multipart/form-data
  /// uploaded
  204 UploadResult204;
  unexpected UploadResultUnexpected;
  other UploadResultOther;
  future UploadResultFuture;
  dataOrThrow: void;
}
