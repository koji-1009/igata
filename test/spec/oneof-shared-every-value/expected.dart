/// A closed member whose every value another member admits is in neither: the third admits every object of the first two, which have no extra.
class Fields {
  String? extra;
}

/// So is one closed to every key: the other admits {}.
class EmptyOrUser {
  String? login;
}

/// Also where the other says the values of several properties: every object of the first has an integer a and no b.
class Wider {
  num? a;
  String? b;
}

class Only {
  String? a;
  closed;
}

class Both {
  String? a;
  int? b;
}

/// And where they are references.
typedef OnlyOrBoth = Both;

/// Closed to every key, or with maxProperties 0, a member's one object is {}: two such members leave x.
enum EmptyObject {
  x('x'),
}

/// Null the first admits alone is left.
enum EmptyOrNull { // or null
  x('x'),
}

/// A member that admits any value is in two with each value of the others: strings, integers and null are in neither, and the values of the other kinds are left.
sealed class Anything { // oneOf
  AnythingMap(Map<String, Object?>),
  AnythingList(List<Object?>),
  AnythingNum(num),
  AnythingBool(bool),
}

/// Where no Dart type says the values the other member leaves, the member that admits any value keeps them, but null, which both admit, is in neither.
typedef LongOrNull = Object;

/// Of objects, those without a are left.
class NoA {
  String? b;
  absent 'a';
}

/// And with a member of contains alone, the arrays none of whose items it admits.
typedef NoNumbers = List<String>;

/// No Dart type says the arrays left, none of whose items contains admits.
typedef NoShortItems = List<String>;

/// Two members that admit every value admit none together.
typedef TwoAll = Never;
