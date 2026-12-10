/// Bounds in a member are not typed: the numbers between them are num.
///
/// Minimum: `1`
/// Maximum: `3`
typedef Decimal = num;

/// Without type the member admits any value outside its bounds' kind.
///
/// Minimum: `1`
/// Maximum: `3`
typedef Any = Object?;

/// allOf members are the same value: the values one lists are those the others' bounds admit.
enum ListedAndBounded {
  $404(404),
}

/// And their lengths.
enum ListedAndLength {
  c('c'),
}

/// And the values the schema itself lists, through members of members; true asks nothing.
enum ListedBesideMember {
  $5(5),
}

/// And through references, to the schemas they reach and their members; one to true asks nothing.
enum ListedBesideRef {
  $5(5),
}

typedef Anything = Object?;

/// Minimum: `3`
typedef AtLeastThree = int;

/// Maximum: `6`
typedef AtMostSix = Object?;
