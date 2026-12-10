/// A $ref to an $anchor or $id that names a component schema refers to that type.
class Node {
  Node? next;
}

typedef Tag = String;

/// An $id with an empty fragment names the resource without it.
class Category {
  Category? parent;
}

class Post {
  Tag? tag;
  PostAuthor? author;
  Node? node;
  String? label;
  PostMember? member;
}

class PostAuthor {
  String? name;
}

class PostMember {
  String? nick;
}
