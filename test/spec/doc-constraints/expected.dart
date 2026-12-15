/// Minimum: `0`
/// Maximum: `100`
/// Multiple of: `5`
typedef Count = int;

/// Minimum: `0.5`
/// Exclusive minimum: `0`
/// Exclusive maximum: `10`
typedef Ratio = num;

/// Minimum: `0`
/// Maximum: `1.7976931348623157e+308`
typedef Amount = num;

/// A code.
///
/// Default: `"AB"`
/// Min length: `2`
/// Max length: `8`
/// Pattern: `^[A-Z]+\d*$`
typedef Code = String;

/// Ended.
///
/// With a line break.
///
/// Max length: `3`
typedef Ended = String;

/// Min items: `1`
/// Max items: `10`
/// Unique items
typedef Tags = List<String>;

/// Min properties: `1`
/// Max properties: `5`
typedef Labels = Map<String, String>;

/// Max length: `4`
typedef Short = Object?;

/// Max length: `4`
typedef OtherKinds = String;

typedef ObjectsAlone = Map<String, Object?>;

enum Listed {
  a('a'),
  bb('bb'),
}

enum ListedByMember {
  a('a'),
}

enum ListedByMembers { // or null
  a('a'),
  b('b'),
}

enum Fixed {
  $3(3),
}

typedef NoCounts = String;

typedef NoBounds = num;

typedef NoUnique = List<int>;

class Owner {
  required Count count;
  /// Maximum: `50`
  Count? limited;
  /// Max length: `40`
  String? name;
  /// A nick.
  ///
  /// Min length: `1`
  /// Max length: `9`
  String? nick;
  /// Max length: `5`
  String? both;
  /// M.
  ///
  /// Max length: `2`
  IgataOmittable<String?> maybe;
}

/// S.
///
/// Max length: `3`
typedef OneLeft = String;

/// S.
///
/// Min length: `1`
typedef NotInteger = String;

/// S.
///
/// Max length: `10`
typedef OrNull = String?;

/// Wide.
class AnyWide {
  String? a;
}

sealed class Shape { // oneOf
  ShapeObject1,
  ShapeString(String),
}

/// Max properties: `1`
class ShapeObject1 implements Shape {
  required num r;
  closed;
}

enum Kinds {
  first(1),
  second(2),
}

/// Second
enum SecondOrNull { // or null
  second(2),
}

/// Min length: `3`
/// Pattern: `^a`
/// Pattern: `b$`
typedef Tightest = String;

/// Min properties: `2`
/// Max properties: `2`
class Window {
  String? a;
}

/// Min items: `2`
/// Max items: `2`
/// Unique items
typedef Few = List<String>;

/// Multiple of: `2`
/// Multiple of: `3`
typedef Step = int;

/// Minimum: `1`
/// Exclusive minimum: `0.5`
/// Maximum: `8`
/// Exclusive maximum: `5`
typedef Range = num;

class Renamed {
  /// Max length: `50`
  /// Pattern: `^[a-z]`
  String? name;
}
