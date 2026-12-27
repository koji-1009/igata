class Holder implements StringListOrHolder, StringListOrHolder2, LabelsEmpty {
  StringOrInt? a;
  IgataOmittable<StringOrInt?> b;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

class Product {
  /// Price
  ///
  /// The price.
  ///
  /// Default: `0`
  /// Minimum: `0`
  @Deprecated('deprecated by the API description')
  StringOrNum? price;
  /// Its id.
  StringOrNum? id;
}

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

class Team implements TeamOrString {
  int? size;
}

typedef Code = String;

/// Members of kinds apart are one union, also referred to, in any order.
class Owned {
  TeamOrString? by;
  TeamOrString? also;
  CodeOrInt? code;
  CodeOrInt? old;
}

sealed class TeamOrString { // oneOf
  Team,
  TeamOrStringString(String),
}

sealed class CodeOrInt { // oneOf
  CodeOrIntCode(Code),
  CodeOrIntInt(int),
}

class Labels {
  List<String>? names;
  List<String?>? marks;
  StringListOrHolder? name;
  StringListOrHolder2? mark;
  /// Max items: `0`
  List<Never>? none;
  LabelsEmpty? empty;
}

sealed class StringListOrHolder { // oneOf
  StringListOrHolderStringList(List<String>),
  Holder,
}

sealed class StringListOrHolder2 { // oneOf
  StringListOrHolder2StringList(List<String?>),
  Holder,
}

sealed class LabelsEmpty { // oneOf
  LabelsEmptyVariant1(List<Never>),
  Holder,
}

sealed class Animal implements AnimalOrString { // oneOf
  Dog,
  AnimalInt(int),
}

/// Its kids are named after their members, as Tree has them through this class.
class Dog implements Animal {
  AnimalOrString? friend;
  TreeOrInt? kids;
}

sealed class AnimalOrString { // oneOf
  Animal,
  AnimalOrStringString(String),
}

sealed class TreeOrInt { // oneOf
  TreeOrIntTree(Tree),
  TreeOrIntInt(int),
}

/// Its union is one with that of a Dog's friend, made while Animal is lowered.
typedef Tree = List<AnimalOrString>;

sealed class RightItem { // anyOf
  RightItemObject1,
  RightItemLeft(Left),
}

class RightItemObject1 implements RightItem {
  Left? x;
}

sealed class LeftItem { // anyOf
  LeftItemString(String),
  LeftItemRight(Right),
}

/// So is that of this one, which Right reaches through a class first.
typedef Left = List<LeftItem>;

/// Its union holds itself through Left, which is lowered before it, and is named by where it is.
typedef Right = List<RightItem>;

sealed class DirsValue { // anyOf
  DirsValueString(String),
  DirsValueDirs(Dirs),
}

/// So is that of a map which holds itself.
typedef Dirs = Map<String, DirsValue>;

/// The class of a tuple is between its union and itself: that is named after its members.
///
/// Min items: `2`
class Duo(String item1, DuoOrInt item2) implements DuoOrInt;

sealed class DuoOrInt { // oneOf
  Duo,
  DuoOrIntInt(int),
}

/// Its lists are of one type, and so its unions.
class Sheet {
  List<Form>? rows;
  List<Form>? lines;
  FormListOrString? a;
  FormListOrString? b;
}

sealed class FormListOrString { // oneOf
  FormListOrStringFormList(List<Form>),
  FormListOrStringString(String),
}

/// A list of any values, in which the lists of Sheet are made.
typedef Form = List<Object?>;

/// Its kids are lowered when Wasp has them.
class Ant {
  List<Wasp>? kids;
  List<Map<String, Wasp>>? homes;
}

/// Its lists are of one type, and so its unions.
class Wasp {
  WaspListOrString? a;
  WaspListOrString? b;
  WaspMapListOrInt? homes;
}

sealed class WaspListOrString { // oneOf
  WaspListOrStringWaspList(List<Wasp>),
  WaspListOrStringString(String),
}

class Bee {
  List<Wasp>? kids;
}

sealed class WaspMapListOrInt { // oneOf
  WaspMapListOrIntWaspMapList(List<Map<String, Wasp>>),
  WaspMapListOrIntInt(int),
}
