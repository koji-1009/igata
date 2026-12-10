/// Min items: `2`
typedef Pair = (String, int);

typedef Open = List<Object?>;

/// Min items: `1`
typedef Rest = List<Object?>;

typedef NoPrefix = List<num>;

/// An item that admits no value ends the arrays.
typedef Ended = List<String>;

typedef EndedShort = Never;

sealed class Shapes { // oneOf
  ShapesVariant1((String, int)),
  ShapesString(String),
  ShapesVariant3((String, String)),
  ShapesVariant4((String, int, bool)),
}

typedef Str = String;

typedef NamedRest = List<String>;

typedef NamedFirst = List<Str>;
