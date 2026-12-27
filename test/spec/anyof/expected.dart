sealed class Value { // anyOf
  ValueInt(int),
  ValueString(String),
}

typedef Anything = Object?;

/// string admits the strings of a pattern beside it.
typedef AnyString = String;

sealed class Shape { // anyOf
  ShapeObject1,
  ShapeObject2,
  ShapeObject3,
}

class ShapeObject1 implements Shape {
  required String kind;
  absent 'radius';
}

class ShapeObject2 implements Shape {
  required String kind;
  required num side;
  closed;
}

class ShapeObject3 implements Shape {
  required String kind;
  required num radius;
}

typedef EmptyOrMap = Map<String, String>;
