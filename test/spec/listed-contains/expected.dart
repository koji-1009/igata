/// contains rejects an array with no string, and asks nothing of x.
enum Containing {
  value1(<Object?>['a']),
  x('x'),
}

/// minContains and maxContains count the strings.
enum Counted {
  value1(<Object?>['a', 'b', 1]),
}

/// contains: true counts every item.
enum CountedAll {
  value1(<Object?>[1, 2]),
}

/// Where no other item is allowed, the item contains matches is the only one.
enum CountedAlone {
  value1(<Object?>[1]),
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

enum Sizes {
  value1(<Object?>[1]),
  value2(<Object?>[1, 2]),
}

/// The counts beside the reference leave values out, too.
enum TwoOrMore {
  value1(<Object?>[1, 2]),
}

enum OneAtMost {
  value1(<Object?>[1]),
}

typedef NonEmpty = Sizes;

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

typedef Pairs = List<BoolOrStringOrInt>;

/// One of each anyOf: 1 is of both, and a string or a boolean of one alone.
enum ListedPairs {
  value1(<Object?>['a', true]),
  value2(<Object?>[1]),
  value3(<Object?>['a', 1]),
}

/// anyOf admits what one of the two contains does.
enum Either {
  value1(<Object?>['a']),
  value2(<Object?>[1]),
}
