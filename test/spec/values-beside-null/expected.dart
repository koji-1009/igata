/// Lengths leave out the strings an enum lists that they reject; null, which they do not constrain, stays.
enum Code { // or null
  a('a'),
}

/// not: { const } is ignored, with a warning, where a kind admits the value by its kind, though null beside it does not.
typedef Name = String?;
