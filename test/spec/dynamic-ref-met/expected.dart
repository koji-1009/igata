class Named {
  required String name;
}

class Aged {
  required int age;
}

/// A page of what the resource it is reached through calls an item.
class Page {
  required List<Object?> data;
  int? total;
}

class NamedPage {
  required List<Named> data;
  int? total;
}

class AgedPage {
  required List<Aged> data;
  int? total;
}

/// Reached through two resources, data is two schemas: each item is both.
class NamedAgedPage {
  required List<NamedAgedPageDataItem> data;
  int? total;
}

class NamedAgedPageDataItem {
  required String name;
  required int age;
}

/// A page of any items adds nothing.
typedef NamedPageAgain = NamedPage;

typedef Items = List<Object?>;

typedef NamedItems = List<Named>;

typedef AgedItems = List<Aged>;

class NamedAgedItemsItem {
  required String name;
  required int age;
}

/// So are the items of a list.
typedef NamedAgedItems = List<NamedAgedItemsItem>;

typedef Keys = Map<String, Object?>;

typedef NamedKeys = Map<String, Named>;

typedef AgedKeys = Map<String, Aged>;

class NamedAgedKeysValue {
  required String name;
  required int age;
}

/// And the values of the keys a pattern matches.
typedef NamedAgedKeys = Map<String, NamedAgedKeysValue>;
