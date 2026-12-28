/// Its child is Child, though the type beside says so too.
sealed class Parent { // oneOf
  ParentObject1,
  ParentObject2,
}

class ParentObject1 implements Parent {
  String get kind => 'branch';
  required Child child;
}

/// The not asks of parent, whose schema reaches this one: it is ignored, though Parent comes first.
class Child {
  Parent? parent;
}

class ParentObject2 implements Parent {
  String get kind => 'leaf';
  Map<String, Object?>? child;
}

/// So where this comes first.
class Item {
  ItemList? list;
}

class ItemList {
  Item? first;
}

class Folder {
  Entry? entry;
}

/// Nor is an if read that asks of folder: the key then declares is a field.
class Entry {
  Folder? folder;
  IgataOmittable<Object?> name;
}
