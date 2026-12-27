/// maxContains 0: no item is of the kind contains names.
typedef NoStrings = List<num>;

/// Dart has no type for the numbers that are not integers: ignored, with a warning.
typedef NoIntegers = List<num>;

/// So for the strings but one.
typedef WithoutX = List<String>;

enum WithoutAItem {
  b('b'),
  c('c'),
}

/// The values items lists that contains rejects.
typedef WithoutA = List<WithoutAItem>;

enum DescribedItemsItem {
  b('b'),
  c('c'),
}

/// So where anyOf members list the values.
typedef DescribedItems = List<DescribedItemsItem>;

enum UnreadItem {
  a('a'),
  b('b'),
}

/// A pattern Dart cannot read decides no item: contains is ignored, with a warning.
typedef Unread = List<UnreadItem>;

/// Object keywords read the objects items lists: {a: 1} has a key, so no item can be one.
typedef NoObject = List<Never>;

/// Keywords of other kinds pass a value: contains admits every string, so no item can be one.
typedef OtherKind = List<Never>;

enum OneArrayItem {
  value1(<Object?>[1]),
}

/// Array keywords the arrays: [1] has no 2, so it is an item contains rejects.
typedef OneArray = List<OneArrayItem>;

/// Array keywords a string passes too.
typedef OtherThanArray = List<Never>;

/// Past prefixItems the items are those items lists that contains rejects, but the first is any string, a among them: `List<String>`, and contains is ignored, with a warning.
typedef PastPrefix = List<String>;

/// It says what it leaves of them where contains admits none of the first.
typedef PastNumber = List<Object?>;

/// The second item, whose schema is that of contains, ends the list before it.
typedef EndedBySame = List<num>;

/// So does one in another member of an allOf.
typedef EndedInMember = List<num>;
