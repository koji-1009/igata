/// What the $dynamicRef does not reach is one schema, inline and by a $ref, in any resource: side's oneOf met with itself has its two members, and each item of names matches contains.
class Base {
  BaseMet? met;
  List<String>? names;
}

class BaseMet {
  BaseMetSide? side;
  String? id;
}

sealed class BaseMetSide { // oneOf
  BaseMetSideLeft,
  BaseMetSideRight,
}

/// Left
class BaseMetSideLeft implements BaseMetSide {
  required String l;
}

/// Right
class BaseMetSideRight implements BaseMetSide {
  required String r;
}

class Counted {
  CountedMet? met;
  List<String>? names;
}

class CountedMet {
  BaseMetSide? side;
  int? id;
}
