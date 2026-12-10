typedef Tags = List<String>;

typedef Listed = List<String>;

/// type that names array alone is an array, which maxItems beside a reference to it leaves: the reference stays.
///
/// Max items: `1`
typedef OneListed = Listed;

typedef Either = List<String>;

/// So are members that all are.
///
/// Max items: `1`
typedef OneEither = Either;

typedef Alias = Tags;

/// So is a $ref to one, through another component.
///
/// Max items: `1`
typedef OneAlias = Alias;

/// Tags, described.
typedef Wrapped = Tags;

/// And an allOf member that is one.
///
/// Max items: `1`
typedef OneWrapped = Wrapped;

/// Tags
typedef Titled = Tags;

/// Its other members need not be arrays.
///
/// Max items: `1`
typedef OneTitled = Titled;

typedef Maybe = List<String>;

/// A member that admits nothing (false, not: {}) leaves the others, arrays all.
///
/// Max items: `1`
typedef OneMaybe = Maybe;

typedef NotOthers = List<String>;

/// One keyword that names arrays is enough: a not that leaves arrays alone,
///
/// Max items: `1`
typedef OneNotOthers = NotOthers;

enum CountedEnum {
  value1(<Object?>['a']),
  none('none'),
}

/// array keywords next to values of other kinds, which pass them,
typedef OneCountedEnum = CountedEnum;

enum TypedPair {
  value1(<Object?>['a', 'b']),
}

/// or array values next to a type that names other kinds.
typedef OneTypedPair = TypedPair;

enum Origin {
  value1(<Object?>[0, 0]),
}

/// A const array is a value of an enum, which minItems leaves too.
typedef AtOrigin = Origin;

enum Corners {
  value1(<Object?>[0, 0]),
  value2(<Object?>[1, 1]),
}

/// So are several.
typedef AtCorner = Corners;
