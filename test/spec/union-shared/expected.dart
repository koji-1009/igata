class Holder {
  StringOrInt? a;
  IgataOmittable<StringOrInt?> b;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}
