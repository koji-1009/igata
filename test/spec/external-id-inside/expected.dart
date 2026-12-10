/// A schema in another file is named however it is reached: by the file's URL, a pointer into it, or the file's $id inside it; once, under its first name.
class Holder {
  Thing? thing;
  Name? name;
  Label? label;
}

/// A file's $ids are known inside it: its $refs reach its schemas by them.
class Thing {
  Name? name;
  Tag? tag;
}

typedef Name = String;

typedef Tag = bool;

/// A file whose $id is its own URL is that one resource.
typedef Label = String;
