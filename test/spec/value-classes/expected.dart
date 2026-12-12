/// A map of itself is a class that holds the map.
class Tree(Map<String, Tree>);

/// One that admits null too holds the rest, and its uses say ?.
class Maybe(List<Maybe?>); // or null

/// So does a record: a list linked by its pairs.
///
/// Min items: `2`
class Cons((int, Cons?)); // or null

/// Of two that reach each other, the one reached first reaches itself through the other's typedef: it is the class.
class Even(List<Odd>);

/// The other, made inside it, is a typedef.
typedef Odd = List<Even>;

/// A record that reaches itself is a class, wherever it is reached from.
///
/// Min items: `2`
class Pair((Outer, Pair));

/// Reached first, it reaches itself only through the class Pair: a typedef.
typedef Outer = List<Pair>;

/// Reached through a class as well, it is that class there too.
///
/// Min items: `2`
class Shape((ShapeItem1, Shape));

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
  Omittable<Maybe?> maybe;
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
  dataOrThrow: Maybe?;
  dataOrNull: Maybe?;
}

// POST treeAdded
webhook treeAdded: TreeAddedWebhook -> TreeAddedWebhookResponse {
  Even? shape; // query
  Cons? body; // application/json
  /// ok
  204 TreeAddedWebhookResponse204;
}
