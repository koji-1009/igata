/// Another schema has each $dynamicAnchor's name too, but none of these is reached through it: each is one type, whichever way it is reached.
class Author {
  Author? mentor;
  Book? book;
}

class Book {
  Book? sequel;
  Author? author;
}

class Editor {
  String? name;
}

class Magazine {
  int? issue;
}
