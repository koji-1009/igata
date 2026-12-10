sealed class Link { // oneOf
  LinkString(String),
  LinkObject2,
}

class LinkObject2 implements Link {
  required String id;
  closed;
}

sealed class Tag { // oneOf
  TagObject1,
  TagString(String),
}

class TagObject1 implements Tag {
  String? name;
  closed;
}

sealed class Words { // oneOf
  WordsStringList(List<String>),
  WordsString(String),
}

sealed class Nest { // oneOf
  NestString(String),
  NestObject2,
}

class NestObject2 implements Nest {
  required NestObject2Kind kind;
  String? x;
}

enum NestObject2Kind {
  a('a'),
  b('b'),
}
