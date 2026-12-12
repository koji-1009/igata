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

sealed class Keyed { // oneOf, or null
  KeyedObject1,
  KeyedList(List<Object?>),
  KeyedString(String),
  KeyedNum(num),
  KeyedBool(bool),
}

class KeyedObject1 implements Keyed {
  required Object? a;
}

/// null passes a $ref to such a member; the keywords next to it are ignored.
class RefMember { // or null
  required Object? a;
}

/// Min items: `1`
typedef Sized = Object?;

/// Without nullable, no null passes.
typedef NotNullable = String;

/// The strings pass a $ref to a member that asks only of arrays; the keywords next to it, object ones among them, are ignored.
typedef SizedMember = String;

typedef SizedBeside = Sized;
