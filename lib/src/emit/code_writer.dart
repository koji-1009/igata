/// Writing Dart source.
library;

import '../ir/semantics_ir.dart';

/// Lines of Dart source, indented by two spaces a level.
final class CodeWriter {
  /// The text written, in parts.
  final List<String> _parts = [];
  int _level = 0;

  /// The indentation of each level so far.
  final List<String> _indents = [''];

  /// Writes [line] at the current indentation (an empty line as is).
  void line([String line = '']) {
    if (line.isEmpty) {
      _parts.add('\n');
      return;
    }
    while (_indents.length <= _level) {
      _indents.add('  ' * _indents.length);
    }
    if (_level > 0) _parts.add(_indents[_level]);
    _parts
      ..add(line)
      ..add('\n');
  }

  /// Writes the lines [other] has written.
  void append(CodeWriter other) => _parts.addAll(other._parts);

  /// Writes [open], the lines [body] writes one level in, then [close].
  void block(String open, void Function() body, [String close = '}']) {
    line(open);
    _level++;
    body();
    _level--;
    line(close);
  }

  /// Writes [body]'s lines one level in.
  void indent(void Function() body) {
    _level++;
    body();
    _level--;
  }

  /// Writes a documentation comment for [doc] (its `default` and
  /// constraints after its title and description), with [extra] lines
  /// after, a paragraph of their own.
  void doc(Doc doc, [List<String> extra = const []]) {
    final constraints = doc.constraints;
    final notes = [
      if (doc.hasDefault) 'Default: ${_codeSpan(jsonText(doc.defaultValue))}',
      if (constraints.isNotEmpty)
        for (final (keyword, label) in _constraintLabels)
          if (constraints[keyword] case final value?)
            for (final v in value is List<Object?> ? value : [value])
              switch (v) {
                true => label,
                final String pattern => '$label: ${_codeSpan(pattern)}',
                _ => '$label: ${_codeSpan(jsonText(v))}',
              },
    ];
    // The title, the description, the notes and the extra lines, each
    // without the empty lines it ends with (a YAML block's line break), one
    // empty line between them.
    final lines = <String>[];
    for (final part in [
      ?doc.title,
      ?doc.description,
      if (notes.isNotEmpty) notes.join('\n'),
      if (extra.isNotEmpty) extra.join('\n'),
    ]) {
      final partLines = _linesOf(part);
      var end = partLines.length;
      while (end > 0 && partLines[end - 1].trim().isEmpty) {
        end--;
      }
      if (end == 0) continue;
      if (lines.isNotEmpty) lines.add('');
      lines.addAll(partLines.take(end));
    }
    for (final text in lines) {
      final trimmed = text.trimRight();
      line(trimmed.isEmpty ? '///' : '/// $trimmed');
    }
  }

  /// Writes `@Deprecated(…)` when [doc] says deprecated.
  void deprecated(Doc doc) {
    if (doc.deprecated) {
      line("@Deprecated('deprecated by the API description')");
    }
  }

  @override
  String toString() => _parts.join();
}

/// The constraints a doc comment notes ([Doc.constraints]), in their order,
/// by their labels: `uniqueItems` alone without a value.
const _constraintLabels = [
  ('minimum', 'Minimum'),
  ('exclusiveMinimum', 'Exclusive minimum'),
  ('maximum', 'Maximum'),
  ('exclusiveMaximum', 'Exclusive maximum'),
  ('multipleOf', 'Multiple of'),
  ('minLength', 'Min length'),
  ('maxLength', 'Max length'),
  ('pattern', 'Pattern'),
  ('minItems', 'Min items'),
  ('maxItems', 'Max items'),
  ('uniqueItems', 'Unique items'),
  ('minProperties', 'Min properties'),
  ('maxProperties', 'Max properties'),
];

/// [text] as a CommonMark code span: between backticks, more of them than
/// [text] has in a row, inside spaces where it has some.
String _codeSpan(String text) {
  var longest = 0;
  var run = 0;
  for (var i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) == 0x60) {
      run++;
      if (run > longest) longest = run;
    } else {
      run = 0;
    }
  }
  if (longest == 0) return '`$text`';
  final fence = '`' * (longest + 1);
  return '$fence $text $fence';
}

/// The line breaks of Dart source (`\r\n`, `\r`, `\n`), at any of which a
/// `///` comment ends: doc text is split into lines there. Nothing else ends
/// one (`*/` does not).
final _lineBreak = RegExp(r'\r\n?|\n');

/// The lines of [text], split at [_lineBreak].
List<String> _linesOf(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c == 0x0a || c == 0x0d) return text.split(_lineBreak);
  }
  return [text];
}

/// [name], a member, as an expression where [locals] are in scope: with
/// `this.` where one of them has its name.
String qualified(String name, Set<String> locals) =>
    locals.contains(name) ? 'this.$name' : name;

/// [name] interpolated in a string literal before [following]: `$name`, or
/// `${name}` where it has a `$` or an identifier character follows.
String interpolated(String name, [String following = '']) =>
    name.contains(r'$') ||
        (following.isNotEmpty && _isIdentifierPart(following.codeUnitAt(0)))
    ? '\${$name}'
    : '\$$name';

/// Whether [c] is an ASCII letter, digit or `_`.
bool _isIdentifierPart(int c) =>
    (c >= 0x30 && c <= 0x39) ||
    (c >= 0x41 && c <= 0x5a) ||
    (c >= 0x61 && c <= 0x7a) ||
    c == 0x5f;

/// [text] as a single-quoted Dart string literal.
String dartString(String text) {
  if (!_escaped(text)) return "'$text'";
  final out = StringBuffer("'");
  for (final rune in text.runes) {
    switch (rune) {
      case 0x5c: // \
        out.write(r'\\');
      case 0x27: // '
        out.write(r"\'");
      case 0x24: // $
        out.write(r'\$');
      case 0x0a:
        out.write(r'\n');
      case 0x0d:
        out.write(r'\r');
      case 0x09:
        out.write(r'\t');
      default:
        if (rune < 0x20 || rune == 0x7f || (rune >= 0xd800 && rune <= 0xdfff)) {
          out.write('\\u{${rune.toRadixString(16)}}');
        } else {
          out.writeCharCode(rune);
        }
    }
  }
  out.write("'");
  return out.toString();
}

/// Whether a character of [text] is escaped in a literal ([dartString]).
bool _escaped(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c < 0x20 ||
        c == 0x7f ||
        c == 0x5c ||
        c == 0x27 ||
        c == 0x24 ||
        (c >= 0xd800 && c <= 0xdfff)) {
      return true;
    }
  }
  return false;
}

/// The body of a single-quoted literal for [text] (without the quotes).
String dartStringBody(String text) {
  final literal = dartString(text);
  return literal.substring(1, literal.length - 1);
}

/// [value], a JSON value a Dart value holds (not [inexact]), as a Dart
/// constant expression.
String dartValue(Object? value) => switch (value) {
  null => 'null',
  String() => dartString(value),
  int() => '$value',
  double() =>
    value == value.truncateToDouble() && value.abs() < 1e15
        ? '${value.toInt()}.0'
        : '$value',
  bool() => '$value',
  // Typed, so that nothing is inferred (strict-inference).
  List<Object?>() => '<Object?>[${value.map(dartValue).join(', ')}]',
  _ =>
    '<String, Object?>{${(value as Map<String, Object?>).entries.map((e) => '${dartString(e.key)}: ${dartValue(e.value)}').join(', ')}}',
};
