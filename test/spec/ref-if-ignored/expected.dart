/// Its if is ignored where it is read, and where it is referred to alike.
enum Letter {
  a('a'),
  b('b'),
}

enum MaybeLetter { // or null
  a('a'),
  b('b'),
}

class Holder {
  Letter? letter;
  /// A letter.
  Letter? described;
  /// In allOf.
  Letter? wrapped;
  Letter? typed;
  Letter? typedWrapped;
  Letter? listed;
  MaybeLetter? notNull;
}
