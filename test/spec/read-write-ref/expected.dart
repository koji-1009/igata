typedef Id = String;

typedef Tag = String;

typedef Secret = String;

/// readOnly / writeOnly on the referenced schema apply to the property; in 3.1 not where the object requires it (id).
class U {
  required Id id;
  Tag? tag;
  String? name;
}

/// readOnly / writeOnly on the referenced schema apply to the property; in 3.1 not where the object requires it (id).
class UInput {
  required Id id;
  Secret? pw;
  String? name;
}
