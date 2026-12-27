/// A map of itself is a class that holds the map.
class Tree(Map<String, Tree>);

/// One that admits null too holds the rest, and its uses say ?.
class Maybe(List<Maybe?>); // or null

/// A tuple that reaches itself is its class, which holds nothing else: a list linked by its pairs.
///
/// Min items: `2`
class Cons(int item1, Cons? item2); // or null

/// Two that reach each other both reach themselves: each is a class.
class Even(List<Odd>);

/// This one too, made inside the other.
class Odd(List<Even>);

/// It does not reach itself: a typedef, also made inside Expr.
typedef Args = List<Expr>;

/// Its items past the second are any value: it is a list of those.
typedef Expr = List<Object?>;

/// Its first item is of the type of the others, also while that is made.
class Rows(List<Row>);

class Row(List<Rows>);

/// Its parts are written out, as those of a class are: Part, which they reach themselves through, is one.
class Book {
  List<Part>? parts;
}

class Part(List<List<Part>>);

/// Its sides reach themselves through those of Back, and none has a name of its own: each is a class.
class Front {
  FrontSides? sides;
}

class FrontSides(List<BackSides>);

class Back {
  BackSides? sides;
}

class BackSides(List<FrontSides>);

/// So is one reached from a typedef it reaches.
///
/// Min items: `2`
class Pair(Outer item1, Pair item2);

/// Reached first, it reaches itself only through the class Pair: a typedef.
typedef Outer = List<Pair>;

/// Reached through a class as well, it is that class there too.
///
/// Min items: `2`
class Shape(ShapeItem1 item1, Shape item2);

class ShapeItem1 {
  Shape? inner;
}

/// One inside a schema is named after where it is.
class Doc {
  DocPath? path;
}

class DocPath(List<DocPath>);

class Holder {
  required Tree tree;
  IgataOmittable<Maybe?> maybe;
}

/// A reference that adds nothing to its type is its declaration.
///
/// Min properties: `1`
typedef Short = Tree;

/// In a union, a variant holds it.
sealed class TreeOrText { // oneOf
  TreeOrTextTree(Tree),
  TreeOrTextString(String),
}

/// A variant holds what is not null.
sealed class MaybeOrText { // oneOf, or null
  MaybeOrTextMaybe(Maybe),
  MaybeOrTextString(String),
}

// POST /trees
mutation putTree: PutTreeOperation -> PutTreeResult {
  Even? shape; // query
  required Tree body; // application/json
  /// the list
  200 PutTreeResult200: Maybe? (application/json);
  unexpected PutTreeResultUnexpected;
  other PutTreeResultOther;
  future PutTreeResultFuture;
  dataOrThrow: Maybe?;
  dataOrNull: Maybe?;
}
