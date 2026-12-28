class Label {
  required String name;
  required String? archivedAt;
}

/// A property that is no longer null.
class Archived {
  required String name;
  required String archivedAt;
}

class User {
  IgataOmittable<String?> name;
}

class Named {
  String? name;
}

typedef Users = List<User>;

/// So of the items of a list.
typedef NamedUsers = List<Named>;

typedef Pair = List<Object?>;

/// A tuple of one length.
///
/// Min items: `2`
class Full(String item1, int item2);

/// Min items: `2`
typedef Row = List<Object?>;

/// And one that maxItems ends.
///
/// Max items: `2`
class Closed(String item1, int item2);

typedef Tags = List<String>;

/// The empty list alone.
///
/// Max items: `0`
typedef NoTags = List<Never>;

/// Min items: `1`
typedef SomeTags = List<String>;

/// No list.
typedef None = Never;

class Base {
  String? id;
}

/// Other keys, of any value.
class Open {
  String? id;
  Map<String, Object?> additionalProperties;
}

/// A length no type says adds nothing.
///
/// Max items: `3`
typedef FewTags = Tags;

/// Nor does a contains, which is ignored.
typedef Admins = FewTags;

/// A not leaves null out too.
class NotNull {
  required String name;
  required String archivedAt;
}

/// Nor does the length of the string at a position.
typedef Couple = Pair;

/// A list whose positions still differ is the typedef it refers to.
///
/// Min items: `1`
typedef Fewer = Couple;

typedef Ended = List<String>;

/// A position that admits no value ends the tuple.
///
/// Min items: `1`
class One(String item1);
