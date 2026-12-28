enum ListedItem {
  a('a'),
  b('b'),
}

/// Read loosely, nullable adds null past an enum too.
///
/// Unique items
typedef Listed = List<ListedItem?>;
