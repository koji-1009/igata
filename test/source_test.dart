// The Dart source written of a document's texts: string literals, constants
// and documentation comments (doc/type-rules.md#doc-comments).
import 'dart:convert';

import 'package:igata/igata.dart';
import 'package:igata/src/emit/code_writer.dart';
import 'package:igata/src/ir/semantics_ir.dart';
import 'package:test/test.dart';

void main() {
  /// The lines written for [doc] and [extra].
  List<String> comment(Doc doc, [List<String> extra = const []]) =>
      const LineSplitter().convert('${CodeWriter()..doc(doc, extra)}');

  test('a string literal escapes what Dart reads otherwise', () {
    for (final (text, literal) in [
      ('', "''"),
      ('a b~é', "'a b~é'"),
      ("it's", r"'it\'s'"),
      (r'$a', r"'\$a'"),
      (r'a\b', r"'a\\b'"),
      ('a\nb\rc\td', r"'a\nb\rc\td'"),
      ('\x00\x1f', r"'\u{0}\u{1f}'"),
      ('\x7f', r"'\u{7f}'"),
      ('\x80', "'\x80'"),
      ('😀', "'😀'"),
      ('\ud7ff', "'\ud7ff'"),
      ('\ud800', r"'\u{d800}'"),
      ('\udfff', r"'\u{dfff}'"),
      ('\ue000', "'\ue000'"),
    ]) {
      expect(dartString(text), literal, reason: jsonEncode(text));
    }
    expect(dartStringBody("it's"), r"it\'s");
  });

  test('a JSON value is a Dart constant of the same value', () {
    for (final (value, source) in [
      (null, 'null'),
      (true, 'true'),
      (-1, '-1'),
      (1.5, '1.5'),
      (1.0, '1.0'),
      (-2.0, '-2.0'),
      (1e21, '1e+21'),
      (-1e21, '-1e+21'),
      ('a', "'a'"),
      (
        [
          1,
          ['a'],
        ],
        "<Object?>[1, <Object?>['a']]",
      ),
      (
        {'a': 1, r'$b': <Object?>[]},
        r"<String, Object?>{'a': 1, '\$b': <Object?>[]}",
      ),
    ]) {
      expect(dartValue(value), source);
    }
  });

  test('an interpolated name ends before what follows it', () {
    for (final following in ['a', 'z', 'A', 'Z', '0', '9', '_', 'ab']) {
      expect(interpolated('id', following), r'${id}', reason: following);
    }
    for (final following in ['', '/', ':', '@', '[', '^', '`', '{', '-', '.']) {
      expect(interpolated('id', following), r'$id', reason: following);
    }
    expect(interpolated(r'in$'), r'${in$}');
  });

  test('a comment is the title, the description, then the notes, an empty '
      'line between them', () {
    expect(
      comment(
        const Doc(
          title: 'T',
          description: 'One.  \n\n  Two.\n\n',
          hasDefault: true,
          defaultValue: {'a': 1},
          constraints: {
            'maximum': 9,
            'minimum': 0.5,
            'pattern': ['^a', r'b$'],
            'uniqueItems': true,
          },
        ),
        ['`GET /`'],
      ),
      [
        '/// T',
        '///',
        '/// One.',
        '///',
        '///   Two.',
        '///',
        '/// Default: `{"a": 1}`',
        '/// Minimum: `0.5`',
        '/// Maximum: `9`',
        '/// Pattern: `^a`',
        r'/// Pattern: `b$`',
        '/// Unique items',
        '///',
        '/// `GET /`',
      ],
    );
    expect(comment(Doc.none), isEmpty);
    expect(comment(const Doc(title: ' \n', description: 'D')), ['/// D']);
    expect(comment(const Doc(hasDefault: true)), ['/// Default: `null`']);
  });

  test('each line break of a text begins a line of the comment', () {
    for (final line in ['\n', '\r', '\r\n']) {
      expect(
        '${CodeWriter()..doc(Doc(description: 'a${line}b'))}',
        '/// a\n/// b\n',
        reason: jsonEncode(line),
      );
    }
  });

  test('a value with backticks is between more of them', () {
    for (final (pattern, span) in [
      ('a`b', '`` a`b ``'),
      ('`a``b`', '``` `a``b` ```'),
      ('``a`', '``` ``a` ```'),
    ]) {
      expect(
        comment(
          Doc(
            constraints: {
              'pattern': [pattern],
            },
          ),
        ),
        ['/// Pattern: $span'],
      );
    }
  });

  test("an operation's comment is its summary and description, and its method "
      'and path', () {
    String operations(Map<String, Object?> says) => generate(
      jsonEncode({
        'openapi': '3.1.0',
        'paths': {
          '/pets': {
            'get': {
              ...says,
              'responses': {
                '204': {'description': 'None.'},
              },
            },
          },
        },
      }),
      url: Uri.parse('file:///api/openapi.json'),
    ).files[operationsFile]!;
    expect(
      operations({'summary': 'The pets.', 'description': 'All of them.'}),
      contains(
        '\n\n/// The pets.\n///\n/// All of them.\n///\n/// `GET /pets`\n'
        'final class GetPetsOperation',
      ),
    );
    expect(
      operations({'summary': 1}),
      contains('\n\n/// `GET /pets`\nfinal class GetPetsOperation'),
    );
    // So is that of its method.
    expect(
      operations({'summary': 'The pets.'}),
      contains(
        '\n  /// The pets.\n  ///\n  /// `GET /pets`\n'
        '  Future<GetPetsResult> getPets()',
      ),
    );
  });

  test("a result variant's comment is the response's description and the "
      "status, a server's its description and URL", () {
    final operations = generate(
      jsonEncode({
        'openapi': '3.1.0',
        'servers': [
          {'url': 'https://api.example.com', 'description': 'Production.'},
          {'url': 'https://{region}.example.com'},
        ],
        'paths': {
          '/pets': {
            'get': {
              'responses': {
                '204': {'description': 'None.'},
                '4XX': {'description': 'Refused.'},
                'default': {'description': 'Failed.'},
              },
            },
          },
        },
      }),
      url: Uri.parse('file:///api/openapi.json'),
    ).files[operationsFile]!;
    for (final (status, description, name) in [
      ('204', 'None.', 'GetPetsResult204'),
      ('4XX', 'Refused.', 'GetPetsResult4XX'),
      ('default', 'Failed.', 'GetPetsResultDefault'),
    ]) {
      expect(
        operations,
        contains('\n/// $description\n///\n/// `$status`\nfinal class $name '),
      );
    }
    expect(
      operations,
      contains(
        '\n  /// Production.\n  ///\n  /// `https://api.example.com`\n'
        '  static Uri server1()',
      ),
    );
    expect(
      operations,
      contains(
        '\n\n  /// `https://{region}.example.com`\n  static Uri server2({',
      ),
    );
  });
}
