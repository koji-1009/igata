/// JSON values as a document says them: compared as JSON Schema compares
/// them, written as JSON text, and whether a Dart number holds them.
library;

import 'dart:convert';

import '../../loader/exact_number.dart';

/// Whether two JSON values are equal as JSON Schema compares them: numbers
/// by value, objects regardless of key order.
bool jsonEquals(Object? a, Object? b) {
  if (a is num && b is num) return a == b;
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!jsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map<String, Object?> && b is Map<String, Object?>) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!jsonEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is ExactNumber && b is ExactNumber) return a.equals(b);
  if (a is num || b is num) return false;
  return a == b;
}

/// [value], a value a document says, as JSON text: an [ExactNumber] as the
/// document writes it.
String jsonText(Object? value) => switch (value) {
  null => 'null',
  String() => _plainJson(value) ? '"$value"' : jsonEncode(value),
  int() || bool() => '$value',
  double() when value == value.truncateToDouble() && value.abs() < 1e15 =>
    '${value.toInt()}.0',
  double() => '$value',
  ExactNumber(:final text) => text,
  List<Object?>() => '[${value.map(jsonText).join(', ')}]',
  _ =>
    '{${(value as Map<String, Object?>).entries.map((e) => '${jsonText(e.key)}: ${jsonText(e.value)}').join(', ')}}',
};

/// Whether JSON writes [text] as it is between its quotes: it has no
/// control character, `"`, `\` or surrogate.
bool _plainJson(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c < 0x20 || c == 0x22 || c == 0x5c || (c >= 0xd800 && c <= 0xdfff)) {
      return false;
    }
  }
  return true;
}

/// Whether [value] is a number no Dart number holds as it is (an
/// [ExactNumber]), or an array or object with one in it.
bool inexact(Object? value) => switch (value) {
  ExactNumber() => true,
  List<Object?>() => value.any(inexact),
  Map<String, Object?>() => value.values.any(inexact),
  _ => false,
};
