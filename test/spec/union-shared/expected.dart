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
