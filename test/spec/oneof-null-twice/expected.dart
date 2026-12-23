/// A null two members admit is in neither, as any value is.
sealed class Either implements Once { // oneOf
  EitherString(String),
  EitherInt(int),
}

/// So it is where the schema is referred to.
typedef Again = Either;

class Pet implements PetOrCar { // or null
  String? name;
}

class Car implements PetOrCar { // or null
  required int wheels;
}

class Holder {
  required Pet pet;
  Either? ref;
  StringOrNum? inline;
  required HolderListed listed;
  IgataOmittable<HolderOnce?> once;
  required PetOrCar named;
  List<Either>? items;
}

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

enum HolderListed {
  a('a'),
  b('b'),
}

sealed class HolderOnce { // oneOf
  HolderOnceString,
  HolderOnceInt(int),
}

enum HolderOnceString implements HolderOnce {
  a('a'),
}

sealed class PetOrCar { // oneOf
  Pet,
  Car,
}

/// And where it is met with another union, which null passes.
typedef BesideAnyOf = Either;

/// One a single member admits stays: the second does, and Either does not.
sealed class Once { // oneOf, or null
  Either,
  OnceBool(bool),
}

typedef OrNull = Either?;

/// A member that is a union itself is the type a reference to it has, which admits null.
sealed class Nested { // oneOf
  NestedObject1,
  NestedString(String),
}

sealed class NestedObject1 implements Nested { // anyOf
  NestedObject1Object1,
  NestedObject1Object2,
}

class NestedObject1Object1 implements NestedObject1 {
  required String a;
}

class NestedObject1Object2 implements NestedObject1 {
  required String b;
}

class Pointing {
  required Nested whole;
  required NestedObject1? part;
}

/// A member of null alone is left with none.
typedef NoValue = String;
