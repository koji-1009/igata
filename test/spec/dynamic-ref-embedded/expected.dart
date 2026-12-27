/// contains reaches the resource alone, whose kind is a string: no item is one.
typedef Flags = List<bool>;

/// The resource is written in this one, whose kind is a boolean: no item is one.
class Page {
  List<String>? names;
}

/// A $ref to a number, which is no schema, says nothing.
class Number {
  IgataOmittable<Object?> any;
}
