/// contains rejects an array with no string, and asks nothing of x.
enum Containing {
  value1(<Object?>['a']),
  x('x'),
}

/// minContains and maxContains count the strings.
enum Counted {
  value1(<Object?>['a', 'b', 1]),
}

/// propertyNames rejects the object with the key b.
enum Named {
  value1(<String, Object?>{'a': 1}),
}

/// A pattern Dart cannot read decides neither: contains is ignored.
enum Undecided {
  value1(<Object?>['a']),
  value2(<Object?>['b']),
}

/// One item is too few, whatever the pattern matches.
enum TooFew {
  value1(<Object?>['a', 'b']),
}

enum Lists {
  value1(<Object?>['a']),
  value2(<Object?>[1]),
}

enum Longer {
  value1(<Object?>['a']),
  value2(<Object?>['a', 'b']),
}

/// The length a not leaves is asked of the values of a $ref too.
enum NotLong {
  value1(<Object?>['a']),
}

/// What the schema asks beside anyOf is asked of each: no true, no array.
enum EitherAndBoth {
  value1(<Object?>['a', true]),
}

/// Every value of Lists passes: it is Lists.
typedef Kept = Lists;

/// One an allOf member's contains rejects.
enum ByMember {
  value1(<Object?>['a']),
}

sealed class BoolOrStringOrInt { // oneOf
  BoolOrStringOrIntBool(bool),
  BoolOrStringOrIntString(String),
  BoolOrStringOrIntInt(int),
}

typedef Mixed = List<BoolOrStringOrInt>;

/// Members of anyOf that are one list type ask what one of the two does, and both what is beside them.
enum ListedMixed {
  value1(<Object?>['a', true]),
  value2(<Object?>[1, true]),
}

/// anyOf admits what one of the two contains does.
enum Either {
  value1(<Object?>['a']),
  value2(<Object?>[1]),
}
