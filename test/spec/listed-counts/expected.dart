enum Lists {
  value1(<Object?>[1]),
  value2(<Object?>[1, 2]),
}

enum Longer {
  value1(<Object?>[1, 2]),
}

enum Shorter {
  value1(<Object?>[1]),
}

typedef NonEmpty = Lists;

enum Pair {
  value1(<Object?>[1, 2]),
}

enum One {
  value1(<Object?>[1]),
}

/// The length a not leaves is asked of the values of a $ref too.
enum NotLong {
  value1(<Object?>[1]),
}

/// At either end.
enum NotShort {
  value1(<Object?>[1, 2]),
}

/// propertyNames rejects the object with the key b.
enum Named {
  value1(<String, Object?>{'a': 1}),
}

enum Unique {
  value1(<Object?>['a']),
}
