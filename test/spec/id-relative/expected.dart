/// Inside a schema with $id, $refs resolve against that $id.
class Res {
  int? child;
  Sibling? sib;
  bool? tag;
}

typedef Sibling = String;

class Other {
  num? tag;
}

class Holder {
  String? examples;
  String? e;
}
