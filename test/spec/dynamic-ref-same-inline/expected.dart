/// A schema with a $dynamicRef is one type inline and by a $ref to it, also where another resource has a $dynamicAnchor of that name.
class Tree {
  TreePair? pair;
  TreePair? other;
}

class TreePair {
  Tree? of;
}

typedef Size = String;
