class Holder {
  StringOrInt? a;
  Omittable<StringOrInt?> b;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}
