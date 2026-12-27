class Tagged implements TaggedOrText {
  Map<String, String>? tags;
}

typedef Named = Tagged;

class Worded {
  List<String>? words;
}

typedef Containing = Worded;

typedef Rows = List<Map<String, String>>;

typedef NamedRows = Rows;

typedef Groups = Map<String, List<String>>;

typedef ContainingGroups = Groups;

/// Min items: `2`
class Pair(Map<String, Object?> item1, String item2);

typedef NamedPair = Pair;

sealed class TaggedOrText { // oneOf
  Tagged,
  TaggedOrTextString(String),
}

typedef NamedOrText = TaggedOrText;

typedef Values = Map<String, Object?>;

typedef ContainingValues = Values;

typedef Items = List<Object?>;

typedef ContainingItems = Items;

class Bag {
  IgataOmittable<Object?> any;
}

typedef NamedBag = Bag;
