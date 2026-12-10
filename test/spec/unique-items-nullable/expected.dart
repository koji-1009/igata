/// nullable adds null to the values of type: `List<bool?>`.
///
/// Unique items
typedef Flags = List<bool?>;

enum ListedItem {
  a('a'),
  b('b'),
}

/// Past an enum without null it adds none.
///
/// Unique items
typedef Listed = List<ListedItem>;

enum ListedNullItem {
  a('a'),
}

/// An enum with null lists it once.
///
/// Unique items
typedef ListedNull = List<ListedNullItem?>;
