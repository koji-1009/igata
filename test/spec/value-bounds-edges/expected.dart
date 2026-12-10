typedef Amount = num;

/// exclusiveMinimum at minimum is the tighter bound; bounds are not typed: int.
///
/// Minimum: `0`
/// Exclusive minimum: `0`
/// Maximum: `2`
typedef Positive = int;

/// Bounds at one value, one of them exclusive, admit none, next to a reference too.
typedef Empty = Never;

/// Bounds leave out the numbers they reject and keep the values of other kinds.
enum MixedEnum {
  true$(true),
  $1(1),
}

/// A member's bounds are not typed where the schema it is a member of is an integer: int; its pattern is for strings only.
///
/// Minimum: `1`
/// Maximum: `3`
typedef MemberBounds = int;
