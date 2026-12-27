sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// A list does not say which items match contains: it is ignored, with a warning.
///
/// Max items: `2`
typedef Bounded = List<StringOrNum>;

/// So without maxItems.
typedef Open = List<String>;

/// So is a maxContains.
typedef AtMostTwo = List<Object?>;

/// minContains 0 asks for no item.
typedef AskedNone = List<String>;

/// Where contains can match only one place, that place is of its type and the length is fixed: a tuple's class.
class OnePlace(num item1, String item2);

/// So where maxItems leaves one such place.
///
/// Max items: `2`
class OneOfTwo(int item1, String item2);

/// Where it can match none, no array is admitted.
typedef NoPlace = Never;

typedef EmptyTuple = Never;

/// An item is more than maxItems 0 admits.
typedef TooShort = Never;

/// minContains above maxContains admits no array.
typedef TooMany = Never;

/// So does maxContains 0 beside the minContains of 1 that contains has alone.
typedef NoneAsked = Never;

/// Every item matches contains: maxContains bounds the length.
typedef EveryItem = List<String>;

/// The one item maxItems admits is of its type.
///
/// Max items: `1`
typedef Single = List<String>;

enum InMemberItem {
  a('a'),
}

/// So where an allOf member has the maxItems: the array is ["a"].
///
/// Max items: `1`
typedef InMember = List<InMemberItem>;

enum InTargetItem {
  a('a'),
}

/// Or the schema a $ref reaches.
typedef InTarget = List<InTargetItem>;

/// Max items: `1`
typedef One = List<Object?>;
