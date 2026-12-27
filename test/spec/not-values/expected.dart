/// Values no member admits by its kind (null and false, for a string) are left out without a warning.
typedef Present = String;

/// Of the booleans, not true leaves false.
enum OnlyFalse {
  false$(false),
}

/// And null beside it.
enum FalseOrNull { // or null
  false$(false),
}

/// Or another kind.
sealed class OnOrText { // oneOf
  OnOrTextString(String),
  OnOrTextBool,
}

enum OnOrTextBool implements OnOrText {
  true$(true),
}
