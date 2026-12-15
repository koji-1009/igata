/// propertyNames: {} asks nothing.
typedef Empty = Map<String, Object?>;

/// Nor does true.
typedef True = Map<String, Object?>;

/// Nor does type: string: every key is a string.
typedef Strings = Map<String, Object?>;

/// Nor does a type that names string among others.
typedef StringsAmong = Map<String, Object?>;

/// Nor do annotations alone.
typedef Annotated = Map<String, Object?>;

/// Without type, one that asks nothing admits any value.
typedef AnyAlone = Object?;

/// An enum without strings lists no key: the object has none.
typedef NoStrings = Map<String, Never>;

/// So one that requires a key admits nothing.
typedef NoStringsRequired = Never;

/// The keys are the enum's strings the keywords for strings admit.
class Short {
  IgataOmittable<Object?> a;
  closed;
}

/// pattern among them.
class Prefixed {
  IgataOmittable<Object?> xA; // 'x-a'
  closed;
}

/// A type that does not name string admits no key: every key is a string.
typedef NotStrings = Map<String, Never>;

/// Without type, false asks only of objects: an object without keys, or a value of another kind.
sealed class NoKeysAlone { // oneOf, or null
  NoKeysAloneVariant1(Map<String, Never>),
  NoKeysAloneList(List<Object?>),
  NoKeysAloneString(String),
  NoKeysAloneNum(num),
  NoKeysAloneBool(bool),
}

/// So does a type that does not name string.
sealed class NotStringsAlone { // oneOf, or null
  NotStringsAloneVariant1(Map<String, Never>),
  NotStringsAloneList(List<Object?>),
  NotStringsAloneString(String),
  NotStringsAloneNum(num),
  NotStringsAloneBool(bool),
}

/// A pattern next to lengths is ignored, with a warning: the map is keyed by any string.
typedef PatternShort = Map<String, String>;

/// A declared property they reject is absent.
class PatternLong {
  String? xAbcdef; // 'x-abcdef'
  absent 'x-a';
}

/// A pattern of fixed text lists the keys it matches that the lengths admit: bb is too long.
class PatternNamed {
  IgataOmittable<Object?> a;
  closed;
}

/// One of classes and counts lists none: it is ignored, with a warning.
typedef PatternTemplateNamed = Map<String, Object?>;

/// The keys are the strings propertyNames admits: not: {} admits none.
typedef NotAll = Map<String, Never>;

/// Keywords for numbers say nothing of the keys.
typedef PatternMinimum = Map<String, String>;

/// maxLength: 0 admits the empty key alone, which a Dart map does not say: ignored, with a warning.
typedef EmptyKey = Map<String, Object?>;

/// Members of propertyNames say which strings it admits too.
class InAllOf {
  String? xA; // 'x-a'
  absent 'b';
}

/// false admits no key, a declared property among them.
typedef FalseDeclared = Map<String, Never>;

enum KeyName {
  a('a'),
}

/// A reference says the strings its target admits.
class ByReference {
  IgataOmittable<Object?> a;
  closed;
}

/// One to another file too, which names no type of its own for it.
class InFile {
  IgataOmittable<Object?> a;
  IgataOmittable<Object?> b;
  closed;
}

/// Keys this schema admits, an object, are no string: no key, read once.
typedef SelfKeys = Map<String, Never>;

/// Nor do lengths next to it ask more of it there.
typedef SelfKeysShort = Map<String, Never>;

/// Patterns in members are ignored too, with a warning.
typedef TwoPatterns = Map<String, Object?>;

/// A declared property they do not both admit is absent.
class InTwoPatterns {
  String? xAY; // 'x-a-y'
  absent 'x-a';
}

/// So is one a member's list leaves out.
class InAllOfNames {
  String? a;
  closed;
}

/// Whatever the patterns, propertyNames of them is ignored, with a warning.
typedef TooManyWays = Map<String, Object?>;

/// A not of a length is ignored, with a warning: propertyNames asks nothing then.
typedef NotUnread = Map<String, Object?>;

/// Lengths without a list of keys are ignored, with a warning.
typedef Unread = Map<String, Object?>;
