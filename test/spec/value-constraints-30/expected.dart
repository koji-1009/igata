/// In 3.0, exclusiveMaximum makes maximum exclusive.
enum Below {
  $1(1),
}

/// false leaves it inclusive.
enum Inclusive {
  $1(1),
  $2(2),
}

/// The integers between the bounds, one of them exclusive, are not typed: int.
///
/// Minimum: `0`
/// Exclusive maximum: `5`
typedef Integers = int;

/// Bounds that meet, one of them exclusive, admit nothing.
typedef Point = Never;
