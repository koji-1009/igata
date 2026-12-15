typedef Nil = Null;

class NullField {
  required Null a;
}

class NilField {
  required Nil a;
}

class NullList {
  required List<Null> a;
}

class NullMap {
  required Map<String, Null> a;
}

class NilListOrNull {
  required List<Nil>? a;
}

class NullExtras {
  String? a;
  Map<String, Null> additionalProperties;
}

sealed class NullsOrText { // oneOf
  NullsOrTextString(String),
  NullsOrTextVariant2(List<Null>),
}

class OptionalNulls {
  IgataOmittable<Null> a;
  IgataOmittable<List<Null>?> b;
  IgataOmittable<Map<String, Null>?> c;
}
