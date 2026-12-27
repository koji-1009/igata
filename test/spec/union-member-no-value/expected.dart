class Circle implements Shape {
  String get kind => 'circle';
  required num radius;
}

class Square implements Shape, Flat {
  String get kind => 'square';
  required num side;
}

class Triangle implements Shape, Flat {
  String get kind => 'triangle';
  required num base;
}

sealed class Shape { // oneOf
  Circle,
  Square,
  Triangle,
}

/// A member is left out where a key it requires has no value.
typedef Round = Circle;

/// Those left are the union.
sealed class Flat { // oneOf
  Square,
  Triangle,
}

/// With none left, there is no value.
typedef Line = Never;

sealed class Envelope { // oneOf
  EnvelopeObject1,
  EnvelopeObject2,
}

class EnvelopeObject1 implements Envelope {
  required Circle data;
}

class EnvelopeObject2 implements Envelope {
  required Square data;
}

/// So where the key is further inside.
class RoundEnvelope {
  required Circle data;
}
