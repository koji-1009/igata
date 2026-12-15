typedef NoPlace = Never;

/// Max items: `2`
class OneOfTwo(int item1, String item2);

/// Max items: `1`
typedef Single = List<String>;

typedef EmptyTuple = Never;

typedef NoStrings = List<int>;

enum ShortItem {
  a('a'),
}

typedef Short = List<ShortItem>;

typedef ShortWords = List<Object?>;

typedef WithoutX = List<String>;

typedef NoneMatch = Never;

typedef OpenContains = List<String>;

typedef NoIntegers = List<num>;

/// Max items: `2`
typedef FirstPlace = List<Object?>;

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

typedef RestAnyOf = List<StringOrInt>;

typedef Str = String;

typedef RestRef = List<String>;

/// Minimum: `1`
sealed class RestKeywordsItem { // oneOf
  RestKeywordsItemObject1,
  RestKeywordsItemList(List<Object?>),
  RestKeywordsItemString(String),
  RestKeywordsItemNum(num),
}

class RestKeywordsItemObject1 implements RestKeywordsItem {
  IgataOmittable<Object?> a;
}

typedef RestKeywords = List<RestKeywordsItem>;

typedef SevenOpen = List<String>;

typedef SevenThen = List<String>;
