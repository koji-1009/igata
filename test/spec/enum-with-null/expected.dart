enum Choice { // or null
  a('a'),
  b('b'),
}

typedef Empty = Never;

sealed class NotNullable { // oneOf
  NotNullableString,
  NotNullableInt(int),
}

enum NotNullableString implements NotNullable {
  a('a'),
  b('b'),
}

class Flags {
  IgataOmittable<bool?> f;
  bool? g;
}
