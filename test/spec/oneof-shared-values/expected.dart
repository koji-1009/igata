/// Of the values the schema lists, one two members admit by their keywords is in neither: a is no longer than 1 and starts with a.
enum ByLength {
  b('b'),
}

/// One a member lists among values of several kinds and another admits by its keywords: a is in neither.
sealed class ByKind { // oneOf
  ByKindString(String),
  ByKindVariant2,
}

enum ByKindVariant2 implements ByKind {
  bb('bb'),
  $1(1),
}

/// And 1, which integer admits: a is left.
sealed class ByType { // oneOf
  ByTypeInt(int),
  ByTypeString,
}

enum ByTypeString implements ByType {
  a('a'),
}

/// One both list, where minItems lets it pass the second.
enum ByItems {
  x('x'),
  y('y'),
}

/// And where required and properties let it pass.
enum ByKeys {
  x('x'),
  y('y'),
}

/// Closed to every key, or with maxProperties 0, a member's one object is {}: two such members leave x.
enum EmptyObject {
  x('x'),
}

/// Null the first admits alone is left.
enum EmptyOrNull { // or null
  x('x'),
}

/// A member that admits every value is in two with any other member's value: the objects without a are left.
class NoA {
  String? b;
  absent 'a';
}

/// And with a member of contains alone, the arrays none of whose items it admits.
typedef NoNumbers = List<String>;

/// true admits every array of the first member, which so are in neither; no Dart type says the arrays left, none of whose items contains admits.
typedef NoShortItems = List<String>;

/// Two members that admit every value admit none together.
typedef TwoAll = Never;
