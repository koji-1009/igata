import 'package:yaml/yaml.dart';

import 'exact_number.dart';
import 'json_parser.dart';
import 'pointer.dart';

/// Parses a YAML 1.2 document (core schema) into the values [parseJson]
/// gives: key order kept, keys as text (`200:` is `"200"`), an alias the very
/// value of the node it names. A merge key `<<` is an ordinary key, reported
/// to [warn]. Throws [JsonSyntaxError] (with the YAML message) on syntax errors,
/// and for `.inf`, `-.inf` and `.nan`, which no JSON number is.
Object? parseYaml(
  String source,
  void Function(String at, String message) warn,
) {
  final YamlNode root;
  try {
    root = loadYamlNode(source);
  } on YamlException catch (e) {
    // package:yaml locates each error it throws.
    final span = e.span!;
    throw JsonSyntaxError(
      span.start.line + 1,
      span.start.column + 1,
      e.message.startsWith('Self-referential') && span.text.startsWith('*')
          ? 'alias ${span.text} is inside the node it names'
          : _firstLine(e.message),
    );
    // ignore: avoid_catching_errors, package:yaml's, of what the text says
  } on RangeError {
    throw _shortNumber(source);
  }
  // The mappings and sequences converted: an alias of one is the value made
  // of it (a scalar's value is made again, equal).
  final converted = Map<YamlNode, Object>.identity();
  // The keys and indexes from the root to the node converted.
  final path = <Object>[];
  Object? convert(YamlNode node) {
    switch (node) {
      case YamlMap():
        if (converted[node] case final done?) return done;
        final map = <String, Object?>{};
        converted[node] = map;
        node.nodes.forEach((k, value) {
          final key = k as YamlNode;
          final name = _keyText(key);
          // Keys package:yaml tells apart may be one text (`200` and '200').
          if (map.containsKey(name)) {
            throw JsonSyntaxError(
              key.span.start.line + 1,
              key.span.start.column + 1,
              'Duplicate mapping key.',
            );
          }
          if (name == '<<' &&
              key is YamlScalar &&
              key.style == ScalarStyle.PLAIN) {
            warn(
              path.fold('#', (at, token) => childPointer(at, '$token')),
              '<< merges mappings only in YAML 1.1; read as a key named <<',
            );
          }
          path.add(name);
          map[name] = convert(value);
          path.removeLast();
        });
        return map;
      case YamlList():
        if (converted[node] case final done?) return done;
        final list = <Object?>[];
        converted[node] = list;
        for (final item in node.nodes) {
          path.add(list.length);
          list.add(convert(item));
          path.removeLast();
        }
        return list;
      default:
        final scalar = node as YamlScalar;
        final value = scalar.value;
        if (value is! double) return value;
        final span = scalar.span;
        final text = _written(scalar);
        final number = numberOf(text, value);
        if (number is double && !number.isFinite) {
          throw JsonSyntaxError(
            span.end.line + 1,
            span.end.column - text.length + 1,
            '$text is not a JSON number',
          );
        }
        return number;
    }
  }

  return convert(root);
}

/// Where the scalar is that `package:yaml` ends with a [RangeError] at, a
/// `!!float` or `!!int` of too few characters: in the first line of [source]
/// with which the lines up to it end so, and still do with the next one that
/// says something, which may have the number of a tag that ends the line.
JsonSyntaxError _shortNumber(String source) {
  final lines = source.split('\n');
  bool ends(int count) {
    try {
      loadYamlNode(lines.take(count).join('\n'));
      return false;
    } on Object catch (e) {
      // A YamlException is of what the lines left out end.
      return e is RangeError;
    }
  }

  bool fails(int count) {
    if (!ends(count)) return false;
    final next = lines.indexWhere((l) => !_blank.hasMatch(l), count);
    return next < 0 || ends(next + 1);
  }

  var (before, line) = (0, lines.length);
  while (line - before > 1) {
    final middle = (before + line) ~/ 2;
    fails(middle) ? line = middle : before = middle;
  }
  final text = lines[line - 1];
  return JsonSyntaxError(
    line,
    text.length - text.trimLeft().length + 1,
    'a !!float of one digit is not read (write 8.0), nor an empty !!float or '
    '!!int',
  );
}

/// A key as text: a string's value, any other key as it is written.
String _keyText(YamlNode key) => switch (key) {
  YamlScalar(value: final String value) => value,
  YamlScalar() => _written(key),
  _ => key.span.text,
};

/// The text of [scalar], a number, `true`, `false` or `null`, without the
/// anchor and tag its span begins with, nor what a tagged one may be written
/// in: quotes (`!!int "200"`) or the lines of a block (`!!int |`).
String _written(YamlScalar scalar) {
  final text = scalar.span.text.replaceFirst(_properties, '').trim();
  return switch (scalar.style) {
    ScalarStyle.PLAIN => text,
    ScalarStyle.LITERAL ||
    ScalarStyle.FOLDED => text.substring(text.indexOf('\n')).trim(),
    _ => text.substring(1, text.length - 1).trim(),
  };
}

String _firstLine(String message) => message.split('\n').first;

/// The anchor and tag a node begins with, and a comment after them.
final _properties = RegExp(r'^(?:(?:[&!]\S*|#.*)(?:\s+|$))+');

/// A line that says nothing: white space, or a comment.
final _blank = RegExp(r'^\s*(#.*)?$');
