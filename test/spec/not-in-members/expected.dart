/// A not in an allOf member is read with the value: of the values the schema lists, those it lists are left out.
enum Nested {
  b('b'),
}

/// Alone, no Dart type leaves them out of every value: ignored, with a warning.
typedef NotAC = Object?;

/// Through a $ref, the target's not is read with the value too; the target's own type ignores it still.
enum ViaRef {
  b('b'),
}

/// Objects whose kind is any value but a: ignored alone.
typedef NotA = Map<String, Object?>;

/// Beside a kind of a or b, b is left: required, as not leaves out the objects without it.
class Picked {
  String get kind => 'b';
}

/// The arrays properties admits are what not leaves out, and of a boolean flag, false is left.
class Flag {
  bool get flag => false;
}

/// Where the schema with it does not say it either, it is ignored, with a warning.
typedef Stays = String;
