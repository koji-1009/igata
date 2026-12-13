/// The kinds of JSON value, as bits.
library;

import '../../loader/exact_number.dart';

/// Kinds of JSON value, as bits. `integer` is a part of `number`.
abstract final class Kind {
  /// `null`.
  static const nul = 1;

  /// `true`, `false`.
  static const boolean = 2;

  /// Numbers with no fraction.
  static const integer = 4;

  /// Numbers with a fraction (with [integer], every number).
  static const fraction = 8;

  /// Every number.
  static const number = integer | fraction;

  /// Strings.
  static const string = 16;

  /// Arrays.
  static const array = 32;

  /// Objects.
  static const object = 64;

  /// Every kind.
  static const all = 127;

  /// The kind of a JSON value (integral doubles are integers).
  static int of(Object? value) => switch (value) {
    null => nul,
    bool() => boolean,
    int() => integer,
    double() => value == value.truncateToDouble() ? integer : fraction,
    ExactNumber() => value.isInteger ? integer : fraction,
    String() => string,
    List<Object?>() => array,
    // The other JSON values are objects.
    _ => object,
  };

  /// The kinds named by a JSON Schema `type` name; `null` for a name JSON
  /// Schema does not have (which says nothing).
  static int? named(String name) => switch (name) {
    'null' => nul,
    'boolean' => boolean,
    'integer' => integer,
    'number' => number,
    'string' => string,
    'array' => array,
    'object' => object,
    _ => null,
  };

  /// The kinds a `type` [type] names, a name or a list of them: a name JSON
  /// Schema does not have, or a value that is no name, says every kind.
  static int ofType(Object? type) {
    var kinds = 0;
    for (final t in type is List<Object?> ? type : [type]) {
      kinds |= (t is String ? named(t) : null) ?? all;
    }
    return kinds;
  }
}
