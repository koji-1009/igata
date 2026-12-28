enum Toggle { // or null
  false$(false),
  auto('auto'),
}

sealed class Size { // anyOf
  SizeString,
  SizeInt(int),
}

enum SizeString implements Size {
  large('large'),
}

typedef Limit = int;

typedef AllShared = Never;

enum MaybeOn { // or null
  true$(true),
}

sealed class OnOrText { // oneOf
  OnOrTextString(String),
  OnOrTextBool,
}

enum OnOrTextBool implements OnOrText {
  true$(true),
}

typedef NullTwice = String;

typedef OnOff = bool;
