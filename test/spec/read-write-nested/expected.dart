/// No readOnly/writeOnly of its own, but Item has one, so Page has a write view too.
class Page {
  List<Item>? items;
}

class Item implements Either {
  required String id;
  Part? part;
}

class Part {
  String? name;
}

/// No readOnly/writeOnly of its own, but Item has one, so Page has a write view too.
class PageInput {
  List<ItemInput>? items;
}

class ItemInput implements EitherInput {
  PartInput? part;
}

class PartInput {
  String? key;
  String? name;
}

class Plain {
  Part? part;
}

class PlainInput {
  PartInput? part;
}

class Bundle {
  int? size;
}

class BundleInput {
  String? token;
  int? size;
}

/// So does a schema with a reference to Item in prefixItems, properties, a union or an allOf; one under a key pattern beside keys of any value is `Map<String, Object?>` in both views.
typedef Pair = List<Item>;

/// So does a schema with a reference to Item in prefixItems, properties, a union or an allOf; one under a key pattern beside keys of any value is `Map<String, Object?>` in both views.
typedef PairInput = List<ItemInput>;

class Named {
  Item? first;
  Map<String, Object?> additionalProperties;
}

class NamedInput {
  ItemInput? first;
  Map<String, Object?> additionalProperties;
}

typedef Keyed = Map<String, Object?>;

sealed class Either { // oneOf
  Item,
  EitherString(String),
}

sealed class EitherInput { // oneOf
  ItemInput,
  EitherInputString(String),
}

class Both {
  required String id;
  Part? part;
  String? note;
}

class BothInput {
  PartInput? part;
  String? note;
}
