import 'package:igata/src/ir/patterns.dart';
import 'package:test/test.dart';

void main() {
  group('matchesEveryString', () {
    test('patterns every string matches', () {
      for (final pattern in [
        '',
        '.*',
        'a*',
        'x?',
        'a{0}',
        '(?:)',
        r'\d*',
        r'[\s\S]*',
        r'^[\s\S]*$',
        r'^[^]*$',
        r'^a$|^[^]*$',
        r'^(?:[\s\S])*$',
        r'^(?:a|[^a])*$',
        r'^[\d\D]*?$',
        r'^(?<all>[\w\W]*)$',
        r'^(?:.|\n|\r|\u{2028}|\u{2029})*$',
        r'^[\u{0}-\u{10FFFF}]*$',
        '^[\\0-\\uDBFF\\u{DC00}-\\u{10FFFF}]*\$',
      ]) {
        expect(matchesEveryString(pattern), isTrue, reason: pattern);
      }
    });

    test('patterns some string does not match', () {
      for (final pattern in [
        r'^$',
        'a',
        '^a',
        r'a$',
        '.',
        r'^.*$',
        r'^[a-z]*$',
        r'^[^a]*$',
        r'^a{0}$',
        r'^.{0,3}$',
        r'^[\s\S]+$',
        r'^😀$',
        r'^[^\u{1F600}]*$',
        '^[\\0-\\uDBFF\\uDC00-\\u{10FFFF}]*\$',
      ]) {
        expect(matchesEveryString(pattern), isFalse, reason: pattern);
      }
    });

    test('patterns it does not read', () {
      for (final pattern in [
        '(?=)',
        r'\b|\B',
        r'(a*)\1',
        r'\p{L}*',
        '[',
        r'\q',
        r'^\-$',
        r'^[a-z]{1,6000}$|',
        r'^(?:[\s\S]*a[\s\S]{13}|x)|',
      ]) {
        expect(matchesEveryString(pattern), isFalse, reason: pattern);
      }
    });
  });

  group('matchSets', () {
    test('no pattern', () {
      expect(matchSets([]), {<int>{}});
    });

    test('one pattern', () {
      expect(matchSets(['']), {
        {0},
      });
      expect(matchSets(['^x-']), {
        <int>{},
        {0},
      });
      expect(matchSets(['[]']), {<int>{}}, reason: 'a class of no character');
    });

    test('a pattern within another', () {
      expect(matchSets(['^x-a', '^x-']), {
        <int>{},
        {1},
        {0, 1},
      });
      expect(matchSets([r'^x-[ab]$', r'^[a-z-]+$']), {
        <int>{},
        {1},
        {0, 1},
      });
      expect(matchSets([r'^a|b$', '^a']), {
        <int>{},
        {0},
        {0, 1},
      }, reason: 'each alternative has its own anchor');
      expect(matchSets([r'^.$', r'^\u{1F600}$']), {
        <int>{},
        {0},
        {0, 1},
      }, reason: 'a character past U+FFFF is one');
    });

    test('patterns of the same strings', () {
      for (final patterns in [
        ['^x-', r'^x-[\s\S]*'],
        ['^\\x41\\u0042\\u{43}\\t\$', '^ABC\t\$'],
        [r'^\cJ$', '^\n\$'],
        [r'^[\b]$', r'^\x08$'],
        [r'^[\-.]$', r'^[.-]$'],
        [r'^\d$', r'^[0-9]$'],
        [r'^\w$', r'^[A-Za-z0-9_]$'],
        [
          r'^\s$',
          r'^[\t\n\v\f\r \u{a0}\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]$',
        ],
        [r'^[a-cb]$', r'^[a-c]$'],
        [r'^a+?$', r'^a+$'],
        [r'^a?$', r'^a{0,1}$'],
        [r'^(?<n>a)$', r'^a$'],
      ]) {
        expect(matchSets(patterns), {
          <int>{},
          {0, 1},
        }, reason: '$patterns');
      }
    });

    test('patterns apart', () {
      for (final patterns in [
        ['^x-', r'^[0-9]+$'],
        [r'^\D$', r'^\d$'],
        [r'^.*$', r'\n'],
        [r'^.*$', r'\r'],
        [r'^.*$', r'\u2028'],
        [r'^.*$', r'\u2029'],
        [r'^a{2,}$', r'^a{0,1}$'],
      ]) {
        expect(matchSets(patterns), {
          <int>{},
          {0},
          {1},
        }, reason: '$patterns');
      }
    });

    test('patterns some strings match both of', () {
      for (final patterns in [
        ['^x-', r'-y$'],
        [r'^x-[aB]$', r'^[a-z-]+$'],
        ['a${r'[\s\S]*a' * 6}', 'b${r'[\s\S]*b' * 6}'],
      ]) {
        expect(matchSets(patterns), {
          <int>{},
          {0},
          {1},
          {0, 1},
        }, reason: '$patterns');
      }
    });

    test('three patterns', () {
      expect(matchSets(['^x-', '^x-a', r'^[0-9]+$']), {
        <int>{},
        {0},
        {0, 1},
        {2},
      });
    });

    test('patterns it does not read', () {
      for (final patterns in [
        ['^x-', '(?=a)'],
        ['(?<=a)b'],
        ['(?<!a)b'],
        [r'\ba'],
        ['^x-', '['],
        [r'a$b'],
        ['a^b'],
        [r'^(a$)'],
        [r'^[a-z]{1,6000}$'],
        [r'^(?:[\s\S]*a[\s\S]{13}|x)', '^x'],
      ]) {
        expect(matchSets(patterns), isNull, reason: '$patterns');
      }
    });
  });

  group('fixedTexts', () {
    test('fixed text anchored at both ends', () {
      for (final (pattern, texts) in [
        (r'^(asc|desc)$', ['asc', 'desc']),
        (r'^v1$|^v2$', ['v1', 'v2']),
        (r'^(?:in|out)(?:put|let)$', ['input', 'inlet', 'output', 'outlet']),
        (r'^a\.b$|^[c]$', ['a.b', 'c']),
        (r'^(a|)$', ['a', '']),
        (r'^$', ['']),
        (r'^(a|a)$', ['a']),
        (r'^[aa]$', ['a']),
        (r'^\u{1F600}$', ['\u{1F600}']),
        (r'^\uD83D\uDE00$', ['\u{1F600}']),
        (r'^\uD800\uDC00$', ['\u{10000}']),
        (r'^\uDBFF\uDFFF$', ['\u{10FFFF}']),
      ]) {
        expect(fixedTexts(pattern), texts, reason: pattern);
      }
    });

    test('patterns of other texts, and those it does not read', () {
      for (final pattern in [
        '',
        'asc|desc',
        r'^asc|desc$',
        r'^[ab]$',
        r'^.$',
        r'^a?$',
        r'^a{2}$',
        r'^(?=a)a$',
        '[',
      ]) {
        expect(fixedTexts(pattern), isNull, reason: pattern);
      }
    });
  });
}
