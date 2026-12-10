typedef Id = String;

typedef Tag = String;

typedef Secret = String;

/// readOnly / writeOnly on the referenced schema apply to the property.
class U {
  required Id id;
  Tag? tag;
  String? name;
}

/// readOnly / writeOnly on the referenced schema apply to the property.
class UInput {
  Secret? pw;
  String? name;
}
