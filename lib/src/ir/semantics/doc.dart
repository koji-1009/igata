/// A schema's annotations, and the value constraints no Dart type says.
library;

import 'kinds.dart';

/// Annotations of a schema, and the value constraints it states, which no
/// Dart type says.
final class const Doc({
  /// `title`.
  final String? title,

  /// `description`.
  final String? description,

  /// `deprecated: true`.
  final bool deprecated = false,

  /// Whether `default` is present.
  final bool hasDefault = false,

  /// `default`.
  final Object? defaultValue,

  /// The value constraints (bounds, `multipleOf`, lengths, `pattern`,
  /// counts, `uniqueItems: true`), by the keyword 2020-12 names each: of
  /// every kind of value, which `Info.noted` leaves to the kinds a schema
  /// admits. `pattern` and `multipleOf` are lists, as a value meets each
  /// that the schemas it meets state.
  final Map<String, Object?> constraints = const {},
}) {
  /// No annotations.
  static const none = Doc();

  /// Whether it has an annotation: anything but [constraints].
  bool get annotates =>
      title != null || description != null || deprecated || hasDefault;

  /// The kind of value the constraint [keyword] ([constraints]) is of.
  static int kindOf(String keyword) => switch (keyword) {
    'minLength' || 'maxLength' || 'pattern' => Kind.string,
    'minItems' || 'maxItems' || 'uniqueItems' => Kind.array,
    'minProperties' || 'maxProperties' => Kind.object,
    _ => Kind.number,
  };

  /// These annotations, where [other], of the same value, fills what they
  /// lack, with the constraints of both: of a keyword both state, the one
  /// that admits fewest values, and each `pattern` and `multipleOf`.
  Doc orElse(Doc other) => Doc(
    title: title ?? other.title,
    description: description ?? other.description,
    deprecated: deprecated || other.deprecated,
    hasDefault: hasDefault || other.hasDefault,
    defaultValue: hasDefault ? defaultValue : other.defaultValue,
    constraints: other.constraints.isEmpty
        ? constraints
        : constraints.isEmpty
        ? other.constraints
        : {
            ...other.constraints,
            for (final MapEntry(:key, :value) in constraints.entries)
              key: _tighter(key, value, other.constraints[key]),
          },
  );

  /// Of [a] and [b], the values of the constraint [keyword] two schemas of
  /// the same value state ([b] `null` where one does not), what the value
  /// meets.
  static Object? _tighter(String keyword, Object? a, Object? b) =>
      switch (keyword) {
        _ when b == null => a,
        'pattern' || 'multipleOf' => [
          ...a as List<Object?>,
          for (final v in b as List<Object?>)
            if (!a.contains(v)) v,
        ],
        'minimum' ||
        'exclusiveMinimum' ||
        'minLength' ||
        'minItems' ||
        'minProperties' => (a as num) < (b as num) ? b : a,
        'uniqueItems' => a,
        _ => (a as num) > (b as num) ? b : a,
      };

  /// These annotations, of a value that may be [other]'s instead: with the
  /// constraints it meets whichever it is. Of a keyword both state, that is
  /// the one that admits most values, and each `pattern` and `multipleOf` of
  /// both.
  Doc either(Doc other) => withConstraints({
    for (final MapEntry(:key, :value) in constraints.entries)
      key: ?_looser(key, value, other.constraints[key]),
  });

  /// Of [a] and [b], the values of the constraint [keyword] two schemas state
  /// ([b] `null` where one does not), what a value of either meets, if
  /// anything.
  static Object? _looser(String keyword, Object? a, Object? b) {
    if (b == null) return null;
    if (a is List<Object?>) {
      final both = a.where((b as List<Object?>).contains).toList();
      return both.isEmpty ? null : both;
    }
    return _tighter(keyword, a, b) == b ? a : b;
  }

  /// These annotations with [constraints] for theirs.
  Doc withConstraints(Map<String, Object?> constraints) => Doc(
    title: title,
    description: description,
    deprecated: deprecated,
    hasDefault: hasDefault,
    defaultValue: defaultValue,
    constraints: constraints,
  );
}
