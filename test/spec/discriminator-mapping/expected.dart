/// A component's name is its value unless mapping has that value: Circle is round, Square and Circle; Square, which mapping gives Circle, has none; a URI reaches an inline member.
sealed class Shape { // oneOf, discriminator 'kind'
  Circle = 'round', 'Square', 'Circle',
  Square,
  ShapeObject3 = 'tri',
}

class Circle implements Shape {
  required String kind;
  required num radius;
}

class Square implements Shape {
  required String kind;
  required num side;
}

class ShapeObject3 implements Shape {
  String get kind => 'tri';
  int? sides;
}
