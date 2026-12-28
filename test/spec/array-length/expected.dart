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

/// So are wider bounds.
///
/// Min items: `1`
/// Max items: `12`
typedef Some = List<String>;

/// And a maxItems of 100.
///
/// Max items: `100`
typedef Hundred = List<String>;

/// Or of 10.
///
/// Max items: `10`
typedef Ten = List<String>;

/// Or bounds of 1 and 100.
///
/// Min items: `1`
/// Max items: `100`
typedef NonEmptyHundred = List<String>;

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

/// A larger minItems is not typed either.
///
/// Min items: `12`
typedef Many = List<String>;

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
/// Max items: `11`
typedef LongHead = List<Object?>;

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

/// A reference stays a reference.
///
/// Max items: `1`
typedef SplitRef = NonEmpty;

/// anyOf members of the same Dart type are one.
typedef Alike = List<List<String>>;

/// So alone.
typedef AlikeAlone = List<String>;

typedef Language = String;

/// Items of a reference are of its type with maxItems too.
///
/// Max items: `3`
typedef Languages = List<Language>;

/// prefixItems of the items' type are a list of it.
typedef Lines = List<List<String>>;

/// Beside a list of the same items, such a list is one with it.
typedef TupleOrArray = List<List<String>>;

/// Any value.
typedef Amount = Object?;

/// Of an integer and a number, num holds both.
typedef IntegerOrNumber = List<num>;

typedef Tags = List<String>;

/// Lists of the same items met with a reference to them are the reference.
typedef AlikeInIntersection = Tags;

/// Array keywords constrain only arrays, so the strings type names pass them.
typedef NotArray = String;
