/// A component's name is its value unless mapping has that value: Circle is round, Square and Circle; Square, which mapping gives Circle, has none; a URI reaches an inline member.
sealed class Shape { // oneOf, discriminator 'kind'
  Circle = 'round', 'Square', 'Circle',
  Square,
  ShapeObject3 = 'tri',
}

class Circle implements Shape, Outline {
  required String kind;
  required num radius;
}

class Square implements Shape, Outline {
  required String kind;
  required num side;
}

class ShapeObject3 implements Shape {
  String get kind => 'tri';
  int? sides;
}

/// Met with another union, a value selects each class of its member, in whichever order they are.
sealed class Labelled { // anyOf, discriminator 'kind'
  LabelledObject1 = 'Circle',
  LabelledObject2 = 'Square',
  LabelledObject3 = 'Circle',
  LabelledObject4 = 'Square',
}

class LabelledObject1 implements Labelled {
  required String name;
  required String kind;
  required num radius;
}

class LabelledObject2 implements Labelled {
  required String name;
  required String kind;
  required num side;
}

class LabelledObject3 implements Labelled {
  required String kind;
  required num radius;
  required Object? code;
}

class LabelledObject4 implements Labelled {
  required String kind;
  required num side;
  required Object? code;
}

class Named {
  required String name;
}

sealed class Outline { // oneOf, discriminator 'kind'
  Circle = 'Circle',
  Square = 'Square',
}

class RedCircle implements Colored {
  required String color;
  required String kind;
  required num radius;
}

class Coded {
  required String code;
}

/// A class of the other union is not the member a value names.
sealed class Colored { // anyOf, discriminator 'kind'
  RedCircle = 'Circle',
  ColoredObject2 = 'Square',
  ColoredObject3 = 'Circle',
  ColoredObject4 = 'Square',
}

class ColoredObject2 implements Colored {
  required String color;
  required String kind;
  required num radius;
  required num side;
}

class ColoredObject3 implements Colored {
  required String code;
  required String kind;
  required num radius;
}

class ColoredObject4 implements Colored {
  required String code;
  required String kind;
  required num side;
}

/// One value of two members does not tell them apart.
sealed class Sized { // oneOf, discriminator 'kind'
  SizedObject1 = 'Circle',
  SizedObject2 = 'Circle',
}

class SizedObject1 implements Sized {
  String? size;
  required String kind;
  required num radius;
}

class SizedObject2 implements Sized {
  int? size;
  required String kind;
  required num radius;
}
