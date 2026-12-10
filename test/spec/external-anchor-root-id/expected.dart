/// A $ref by a file's URL reaches the schema resource its root's $id makes it: an $anchor in it, whose $refs resolve against that $id.
class Holder {
  Name? name;
}

class Name {
  Tag? tag;
}

typedef Tag = bool;
