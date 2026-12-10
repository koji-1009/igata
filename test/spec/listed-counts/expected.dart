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

enum Unique {
  value1(<Object?>['a']),
}
