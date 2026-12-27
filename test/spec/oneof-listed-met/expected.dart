/// a is of both members of the oneOf, so of neither, also beside another union.
enum Beside {
  $1(1),
}

/// And where a reference reaches the two.
enum ByRef {
  $1(1),
}

/// A string of more than three characters is of one member.
sealed class Both { // anyOf
  BothString(String),
  BothInt(int),
}

/// The other union lists the values.
enum ListedByOther {
  $1(1),
  $2(2),
}

/// null is of both members.
enum Nulls {
  a('a'),
  $1(1),
}
