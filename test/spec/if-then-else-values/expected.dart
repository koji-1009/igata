class Base {
  BaseKind? kind;
}

enum BaseKind {
  a('a'),
  b('b'),
  c('c'),
}

/// if: false admits nothing: else applies.
class Never2 {
  required Object? b;
}

/// if: true admits everything: then applies.
class Always {
  required Object? a;
}

/// if admits the objects without a, and names b and c, which it asks nothing of: a class without a, with x, and one with a and y.
sealed class Properties { // oneOf
  PropertiesObject1,
  PropertiesObject2,
}

class PropertiesObject1 implements Properties {
  IgataOmittable<Object?> b;
  /// any
  IgataOmittable<Object?> c;
  required Object? x;
  absent 'a';
}

class PropertiesObject2 implements Properties {
  IgataOmittable<Object?> b;
  /// any
  IgataOmittable<Object?> c;
  required Object? y;
  required Object? a;
}

/// The values meet where the schema and its $ref target declare them, and the target is read once.
sealed class Derived { // oneOf
  DerivedObject1,
  DerivedObject2,
}

class DerivedObject1 implements Derived {
  DerivedObject1Kind? kind;
  required Object? x;
}

enum DerivedObject1Kind {
  a('a'),
}

class DerivedObject2 implements Derived {
  String get kind => 'b';
  required Object? y;
}

/// An if on the values of const, boolean and null: a class where flag is true or absent, and one where it is false.
sealed class Listed { // oneOf
  ListedObject1,
  ListedObject2,
}

class ListedObject1 implements Listed {
  ListedObject1One? one;
  ListedObject1Flag? flag;
  IgataOmittable<Null> none;
  required Object? x;
}

enum ListedObject1One {
  a('a'),
}

enum ListedObject1Flag {
  true$(true),
}

class ListedObject2 implements Listed {
  ListedObject2One? one;
  bool get flag => false;
  IgataOmittable<Null> none;
  required Object? y;
}

enum ListedObject2One {
  a('a'),
}

/// An if of the values of several keys, by bounds, patterns, types and arrays, is ignored, with a warning: Dart has no type for the objects it does not admit.
class Values {
  ValuesCode? code;
  ValuesName? name;
  IgataOmittable<ValuesV?> v;
  ValuesW? w;
  IgataOmittable<Object?> x;
}

enum ValuesCode {
  $200(200),
  $404(404),
}

enum ValuesName {
  ab('ab'),
  cd('cd'),
}

enum ValuesV {
  a('a'),
  $1(1),
  $1_5(1.5),
  true$(true),
  value5(<Object?>[1]),
  value6(<String, Object?>{'a': 1}),
}

enum ValuesW {
  value1(<Object?>[1]),
  value2(<String, Object?>{'a': 1}),
}

/// Array keywords without type let the other kinds the schema can be pass.
///
/// Min items: `1`
typedef Items = List<Object?>?;

/// Parts of different kinds are read: the integers, then the strings.
sealed class Integer { // oneOf
  IntegerInt(int),
  IntegerString(String),
}

/// An if on how many keys there are is ignored, with a warning.
typedef Count = Map<String, Object?>;

/// But one on the keys of the objects a property lists is read: each has one, so if admits every object and then applies.
class ListedCount {
  ListedCountO? o;
  required Object? x;
}

enum ListedCountO {
  value1(<String, Object?>{'a': 1}),
}

enum PartsListed {
  b('b'),
}

typedef ThenString = String;
