/// Alone, the objects if does not admit are those with a flag of any value but true, which no Dart type says: ignored, with a warning.
typedef Typed = Map<String, Object?>;

/// In an allOf member it is read with the schema: the flag is a boolean, and false the one value left.
class Member {
  bool get flag => false;
}

/// So it is in a $ref target, which is ignored in its own type still.
class Target {
  bool get flag => false;
}

/// With else, else is read for every value, with a warning.
sealed class EveryValue { // anyOf
  EveryValueObject1,
  EveryValueObject2,
}

class EveryValueObject1 implements EveryValue {
  EveryValueObject1Flag? flag;
  required Object? a;
}

enum EveryValueObject1Flag {
  true$(true),
}

class EveryValueObject2 implements EveryValue {
  IgataOmittable<Object?> flag;
  required Object? b;
}
