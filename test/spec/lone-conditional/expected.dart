/// An if without then or else asks nothing (JSON Schema 2020-12, 10.2.2): a value two members admit is left out.
enum OneOfIf {
  x('x'),
}

/// Nor does a then without if.
enum OneOfThen {
  x('x'),
}

/// Nor an else without if.
enum OneOfElse {
  x('x'),
}

/// So not leaves out what the rest of its schema admits.
enum NotIf {
  b('b'),
}

/// The same for an else without if.
enum NotElse {
  b('b'),
}

/// A not whose schema has only an if admits nothing.
typedef NotOnlyIf = Never;

/// And beside the schema's own keywords they ask nothing.
typedef Alone = String;

/// not: { not: X } is X beside one.
enum NotNotNot {
  b('b'),
}

/// propertyNames leaves out the key its not lists beside one.
class NamesLeftOut {
  Map<String, String> additionalProperties;
  absent 'id';
}

/// oneOf members that require keys alone exclude each other beside one.
sealed class OneOfKeys { // oneOf
  OneOfKeysObject1,
  OneOfKeysObject2,
}

class OneOfKeysObject1 implements OneOfKeys {
  required String a;
  absent 'b';
}

class OneOfKeysObject2 implements OneOfKeys {
  required String b;
  absent 'a';
}

/// Beside unevaluatedProperties an if evaluates, so a declaration with one admits more than a member's property without it: the member asks more than its keys, and the members do not exclude each other.
sealed class DeclaredIfEvaluates { // oneOf
  DeclaredIfEvaluatesObject1,
  DeclaredIfEvaluatesObject2,
}

class DeclaredIfEvaluatesObject1 implements DeclaredIfEvaluates {
  required Map<String, Never> a;
  String? b;
}

class DeclaredIfEvaluatesObject2 implements DeclaredIfEvaluates {
  Map<String, Object?>? a;
  required String b;
}
