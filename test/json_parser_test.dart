import 'package:igata/src/loader/exact_number.dart';
import 'package:igata/src/loader/json_parser.dart';
import 'package:test/test.dart';

void main() {
  String error(String source) {
    try {
      parseJson(source);
    } on JsonSyntaxError catch (e) {
      return '${e.line}:${e.column}: ${e.message}';
    }
    fail('no error for $source');
  }

  group('values', () {
    test('objects keep their key order', () {
      final value = parseJson('{"b": [true, false, null], "a": "x"}');
      expect(value, {
        'b': [true, false, null],
        'a': 'x',
      });
      expect((value! as Map<String, Object?>).keys, ['b', 'a']);
    });

    test('escapes', () {
      const u = r'\u';
      expect(
        parseJson(
          r'"\/\b\f\n\r\t\"\\'
          '${u}0041${u}d83d${u}de00"',
        ),
        '/\b\f\n\r\t"\\A😀',
      );
    });

    test('numbers', () {
      expect(parseJson('0'), isA<int>().having((n) => n, 'value', 0));
      expect(parseJson('-12'), isA<int>().having((n) => n, 'value', -12));
      expect(parseJson('1.5e3'), isA<double>().having((n) => n, 'value', 1500));
      expect(parseJson('1e-2'), 0.01);
      expect(parseJson('2E+2'), isA<double>().having((n) => n, 'value', 200));
      expect(
        parseJson('12345678901234567890'),
        isA<double>().having((n) => n, 'value', 12345678901234567890.0),
      );
      expect(
        parseJson('1e400'),
        isA<ExactNumber>()
            .having((n) => n.text, 'text', '1e400')
            .having((n) => n.isInteger, 'isInteger', true),
      );
    });
  });

  test('errors', () {
    for (final (source, message) in [
      ('', '1:1: unexpected end of input'),
      ('{} x', '1:4: unexpected characters after the JSON value'),
      ('{"a": @}', '1:7: unexpected character "@"'),
      ('{"😀": @}', '1:7: unexpected character "@"'),
      ('{"a": tru}', '1:7: unexpected character "t"'),
      ('{a: 1}', '1:2: unexpected character "a"'),
      ('{"a": 1, "a": 2}', '1:10: duplicate key "a"'),
      ('{"a" 1}', "1:6: expected ':'"),
      ('{"a"', '1:5: unexpected end of input'),
      ('{"a": 1 "b": 2}', "1:9: expected ',' or '}'"),
      ('{"a": 1', '1:8: unexpected end of input'),
      ('{"a": 1,}', '1:9: trailing comma'),
      ('[1,]', '1:4: trailing comma'),
      ('[1 2]', "1:4: expected ',' or ']'"),
      ('[1', '1:3: unexpected end of input'),
      ('"abc', '1:5: unexpected end of input in string'),
      ('"a\u{1}b"', '1:3: control character in string'),
      (r'"\u12G4"', '1:2: invalid escape sequence'),
      (r'"\u12', '1:6: unexpected end of input in string'),
      (r'"\x"', '1:2: invalid escape sequence'),
      (r'"\', '1:3: unexpected end of input in string'),
      ('-x', '1:1: invalid number'),
      ('1.', '1:1: invalid number'),
      ('1e', '1:1: invalid number'),
      (
        r'{"a\"\\\n\r\t\u0001": 1, "a\"\\\n\r\t\u0001": 2}',
        r'1:26: duplicate key "a\"\\\n\r\t\u0001"',
      ),
      ('{\r\n\t"a": @\r\n}', '2:7: unexpected character "@"'),
    ]) {
      expect(error(source), message, reason: source);
    }
  });
}
