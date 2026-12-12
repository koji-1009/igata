class Item {
  required int id;
  required String name;
}

/// In 3.0 the keywords beside a $ref are ignored, nullable among them: the member is the $ref alone.
typedef Nullable = Item;

/// In 3.0 the keywords beside a $ref are ignored, nullable among them: the member is the $ref alone.
class NullableInput {
  required String name;
}

typedef Labeled = Item;
