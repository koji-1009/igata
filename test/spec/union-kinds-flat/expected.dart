/// A type JSON Schema does not have admits every value: of the objects, those with a, and the values of every other kind, each once.
sealed class Typeless { // anyOf, or null
  TypelessList(List<Object?>),
  TypelessString(String),
  TypelessNum(num),
  TypelessBool(bool),
  TypelessObject2,
}

class TypelessObject2 implements Typeless {
  required Object? a;
  closed;
}
