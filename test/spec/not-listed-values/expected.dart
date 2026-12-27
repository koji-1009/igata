/// not const null leaves every other kind, as not type null does.
typedef NotNull = Object;

/// not of values with other keywords leaves out the values they admit.
enum NotTyped {
  b('b'),
  $1(1),
}

/// a is of its enum but shorter than 2, so it does not leave a out.
enum NotEveryKeyword {
  a('a'),
  b('b'),
}

/// A not no Dart type says is decided on each listed value: dependentRequired admits the second and third, so the first is left.
enum NotDependent {
  value1(<String, Object?>{'a': 1}),
}

/// uniqueItems admits [1, 2]: [1, 1] is left.
enum NotUnique {
  value1(<Object?>[1, 1]),
}

enum Longer {
  value1(<Object?>['a']),
  value2(<Object?>['a', 'b']),
}

/// The length a not leaves is asked of the values of a $ref too.
enum NotLong {
  value1(<Object?>['a']),
}

/// A not in it takes a out of its enum, so a is left.
enum NestedNot {
  a('a'),
}

/// A pattern Dart cannot read in that not decides nothing.
enum NestedNotUnread {
  a('a'),
  b('b'),
}
