/// Min items: `2`
class Pair(String item1, int item2);

typedef Open = List<Object?>;

/// Min items: `1`
typedef Rest = List<Object?>;

typedef NoPrefix = List<num>;

/// An item that admits no value ends the arrays.
typedef Ended = List<String>;

typedef EndedShort = Never;

sealed class Shapes { // oneOf
  ShapesList1,
  ShapesString(String),
  ShapesList3,
  ShapesList4,
}

/// Min items: `2`
class ShapesList1(String item1, int item2) implements Shapes;

/// Min items: `2`
class ShapesList3(String item1, String item2) implements Shapes;

/// Min items: `3`
class ShapesList4(String item1, int item2, bool item3) implements Shapes;

typedef Str = String;

typedef NamedRest = List<String>;

typedef NamedFirst = List<Str>;
