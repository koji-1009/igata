sealed class Value { // anyOf
  ValueInt(int),
  ValueString(String),
}

typedef Anything = Object?;

/// string admits the strings of a pattern beside it.
typedef AnyString = String;

/// A list of numbers holds one of integers.
typedef Numbers = List<num>;

sealed class Contact { // anyOf
  ContactObject1,
  ContactObject2,
}

class ContactObject1 implements Contact {
  required String email;
  String? phone;
}

class ContactObject2 implements Contact {
  String? email;
  required String phone;
}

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

sealed class Pet { // oneOf
  PetString(String),
  Pet2List(List<Pet2>),
}

class Pet2 {
  String? x;
}
