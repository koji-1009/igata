sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// A list does not say which items match contains: it is ignored, with a warning.
///
/// Max items: `2`
typedef Pair = List<StringOrNum>;

/// Where contains can match only one place, that place is of its type and the length is fixed: a tuple's class.
class Prefixed(num item1, String item2);

/// Between minItems and maxItems, contains is ignored, with a warning.
///
/// Min items: `2`
/// Max items: `3`
typedef Longer = List<StringOrNum>;

/// So for a larger maxItems.
///
/// Max items: `50`
typedef TooMany = List<StringOrNum>;

/// And without maxItems.
typedef Open = List<StringOrNum>;
