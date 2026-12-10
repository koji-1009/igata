enum CadenceItem {
  hourly('hourly'),
  daily('daily'),
  weekly('weekly'),
}

/// Items of listed values, each once, are a list of their enum; how many there can be is not typed.
///
/// Min items: `1`
/// Unique items
typedef Cadence = List<CadenceItem>;

enum BoundedItem {
  a('a'),
  b('b'),
  c('c'),
  d('d'),
}

/// Nor is a maxItems below that.
///
/// Max items: `2`
/// Unique items
typedef Bounded = List<BoundedItem>;

/// Booleans, two values, are a list of bool.
///
/// Unique items
typedef Flags = List<bool>;

enum RepeatedItem {
  a('a'),
  b('b'),
}

/// A value listed twice is one.
///
/// Unique items
typedef Repeated = List<RepeatedItem>;

/// A minItems past them admits no array.
typedef TooMany = Never;

/// After prefixItems, which may be any string, the listed values leave a list of String.
///
/// Unique items
typedef Prefixed = List<String>;

/// Items of any string are as many as any.
///
/// Unique items
typedef Strings = List<String>;

/// uniqueItems asks nothing of other kinds: without type, any value.
///
/// Unique items
typedef Typeless = Object?;
