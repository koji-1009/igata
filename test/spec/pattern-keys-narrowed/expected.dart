/// No key propertyNames admits matches ^y-: its type is left out of the values.
typedef NamesApart = Map<String, String>;

/// Every key propertyNames admits matches ^x-: the values are its type.
typedef NamesOpen = Map<String, num>;

typedef NamesTwo = Map<String, num>;

typedef NamesTwoPatterns = Map<String, num>;

/// Every key propertyNames admits matches both patterns: the values are of both types.
typedef NamesWithinTwo = Map<String, int>;

/// Keys propertyNames admits may match the pattern or not: values that differ by key are `Map<String, Object?>`, with a note.
typedef NamesTooMany = Map<String, Object?>;

class NamesWithProperty {
  String? xAb; // 'x-ab'
  Map<String, StringOrNum> additionalProperties;
}

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// So where some keys propertyNames admits match -y$ and some do not.
typedef NamesSomeKeysOfBoth = Map<String, Object?>;

sealed class NumOrBool { // oneOf
  NumOrBoolNum(num),
  NumOrBoolBool(bool),
}

/// ^[a-z-]+$ matches both keys of ^x-[ab]$: they have its type too, so the values are its type.
typedef UnwrittenIncludes = Map<String, NumOrBool>;

typedef UnwrittenSome = Map<String, Object?>;

/// ^[a-z-]+$ matches some keys of ^x- and not others: `Map<String, Object?>`, with a note.
typedef UnwrittenAnyText = Map<String, Object?>;

typedef NamesUnwritten = Map<String, num>;

/// So for the keys propertyNames admits, beside additionalProperties.
typedef NamesUnwrittenAnyText = Map<String, Object?>;

/// A pattern of some keys keys a map too.
typedef FiniteKeys = Map<String, num>;

typedef FiniteNames = Map<String, num>;

/// a has both patterns' types, which admit no value.
class NamedTwice {
  num? b;
  absent 'a';
}

class NamedTwiceClosed {
  num? b;
  absent 'a';
  closed;
}

/// ^x-[\s\S]+ matches every key of ^x-a: they have its type too, so the values are its type.
typedef UnwrittenWithin = Map<String, NumOrBool>;

typedef UnwrittenApart = Map<String, Object?>;

typedef NamesUnwrittenWithin = Map<String, num>;
