/// In 3.0, nullable adds null to type, and null passes members without type.
sealed class Pages { // anyOf, or null
  PagesObject1,
  PagesObject2,
}

class PagesObject1 implements Pages {
  String? buildType; // 'build_type'
  required String source;
}

class PagesObject2 implements Pages {
  required String buildType; // 'build_type'
  String? source;
}

class Keyed {
  required Object? a;
}

/// null passes a $ref to such a member; the keywords next to it are ignored.
typedef RefMember = Keyed?;

/// Min items: `1`
typedef Sized = List<Object?>;

/// Without nullable, no null passes.
typedef NotNullable = String;

/// The strings pass a $ref to an array member; the keywords next to it, object ones among them, are ignored.
typedef SizedMember = String;

/// type next to a $ref is ignored too.
typedef SizedBeside = Sized;
