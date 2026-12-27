/// Pattern: `^[0-9]{3}`
typedef Leading = String;

/// Pattern: `[0-9]{3}$`
typedef Trailing = String;

/// A reference that adds only a pattern adds nothing: the first reference stays.
typedef BothEnds = Leading;
