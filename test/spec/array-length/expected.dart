/// A length is not typed: minItems leaves a list of the items.
///
/// Min items: `1`
typedef NonEmpty = List<String>;

/// A fixed length of items alike is a list too.
///
/// Min items: `2`
/// Max items: `2`
typedef Pair = List<num>;

/// So are lengths between bounds.
///
/// Min items: `1`
/// Max items: `2`
typedef UpToTwo = List<String>;

/// So is maxItems alone.
///
/// Max items: `3`
typedef Few = List<String>;

/// Lists of bounded length are lists as items too.
typedef Rows = List<List<String>>;

/// So are lists with minItems.
typedef Groups = List<List<String>>;

typedef PaymentMethodItem = String;

/// Items of a reference are of its type.
///
/// Min items: `2`
typedef PaymentMethods = List<PaymentMethodItem>;

/// A maxItems beside a reference leaves the reference.
///
/// Max items: `5`
typedef ShortNonEmpty = NonEmpty;

class ObjectsItem {
  required String name;
}

/// Object items are a class named for the items.
///
/// Max items: `2`
typedef Objects = List<ObjectsItem>;

/// maxItems 0 admits only the empty array.
///
/// Max items: `0`
typedef Empty = List<Never>;

/// maxItems below minItems admits nothing.
typedef Contradiction = Never;

/// Items that differ by position, of a length that varies, are `List<Object?>`, with a note.
///
/// Max items: `2`
typedef Head = List<Object?>;

/// maxItems inside prefixItems leaves out the rest of them.
///
/// Max items: `1`
typedef Short = List<String>;

/// Items past prefixItems that differ from them, of a length that varies, are `List<Object?>`, with a note.
///
/// Min items: `1`
/// Max items: `3`
typedef HeadUpTo = List<Object?>;

/// Where one position's type holds the others', the list is of it, without a note.
///
/// Max items: `2`
typedef AnyHead = List<Object?>;

/// Where minItems requires items past prefixItems that differ from them, the list is `List<Object?>`, with a note.
///
/// Min items: `3`
typedef Long = List<Object?>;

/// maxItems past prefixItems with items false adds no item.
///
/// Max items: `3`
typedef ClosedLonger = List<String>;

/// maxItems inside them leaves out the rest of them.
///
/// Max items: `1`
typedef ClosedShorter = List<String>;

/// minItems past prefixItems with items false admits nothing.
typedef Unreachable = Never;

/// minItems without type asks only of arrays, as JSON Schema says: the value is any.
///
/// Min items: `2`
typedef AtLeastTwo = Object?;

/// So does maxItems.
///
/// Max items: `1`
typedef AtMostOne = Object?;

/// allOf members meet item by item: minItems in another member is not typed.
///
/// Min items: `2`
typedef Split = List<String>;

/// maxItems in another member is not typed either.
///
/// Min items: `1`
/// Max items: `1`
typedef SplitMax = List<String>;

enum SplitItemsItem {
  a('a'),
}

/// But items in another member meet.
typedef SplitItems = List<SplitItemsItem>;

/// minItems past a closed tuple in another member admits nothing.
typedef SplitClosed = Never;

/// A minContains where every item matches is a length: not typed.
typedef ContainsMany = List<Object?>;

/// Nor where unevaluatedItems leaves only the items contains matches.
typedef SoleMany = List<String>;
