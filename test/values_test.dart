// The values a schema's own keywords for one kind admit, as
// doc/type-rules.md says them: lengths, bounds, `multipleOf` and `pattern`;
// counts; and how a media type's content is read.
import 'package:igata/src/ir/values.dart';
import 'package:igata/src/loader/document.dart';
import 'package:test/test.dart';

void main() {
  /// Whether [schema] admits each of [admitted] and none of [rejected].
  void checks(
    Map<String, Object?> schema, {
    List<Object?> admitted = const [],
    List<Object?> rejected = const [],
    OasVersion version = OasVersion.v31,
  }) {
    final admits = admitting(schema, version);
    for (final v in admitted) {
      expect(admits(v), isTrue, reason: '$schema admits $v');
    }
    for (final v in rejected) {
      expect(admits(v), isFalse, reason: '$schema rejects $v');
    }
  }

  test('lengths of strings are counted in characters', () {
    checks({'minLength': 2}, admitted: ['ab', 'abc'], rejected: ['', 'a']);
    checks({'maxLength': 1}, admitted: ['', 'a', '😀'], rejected: ['ab']);
    checks({'minLength': 2}, rejected: ['😀']);
  });

  test('a pattern matches anywhere, and one Dart cannot read says nothing', () {
    checks({'pattern': '^a'}, admitted: ['ab'], rejected: ['ba', '']);
    checks({'pattern': 'b'}, admitted: ['abc'], rejected: ['ac']);
    checks({'pattern': '('}, admitted: ['', 'a']);
    expect(patternMatches('b', 'abc'), isTrue);
    expect(patternMatches('^b', 'abc'), isFalse);
    expect(patternMatches('(', 'abc'), isNull);
  });

  test('lengths of arrays', () {
    checks(
      {'minItems': 1, 'maxItems': 2},
      admitted: [
        [1],
        [1, 2],
      ],
      rejected: [
        <Object?>[],
        [1, 2, 3],
      ],
    );
    checks(
      {'minItems': 1},
      admitted: [
        [1, 2, 3],
      ],
      rejected: [<Object?>[]],
    );
    checks(
      {'maxItems': 0},
      admitted: [<Object?>[]],
      rejected: [
        [1],
      ],
    );
  });

  test('bounds, the tighter of two', () {
    checks({'minimum': 3}, admitted: [3, 3.0, 4], rejected: [2, 2.9]);
    checks({'maximum': 3}, admitted: [3, 2], rejected: [4, 3.1]);
    checks({'exclusiveMinimum': 3}, admitted: [3.1], rejected: [3, 2]);
    checks({'exclusiveMaximum': 3}, admitted: [2.9], rejected: [3, 4]);
    checks({'minimum': 3, 'exclusiveMinimum': 3}, admitted: [4], rejected: [3]);
    checks({'minimum': 5, 'exclusiveMinimum': 3}, admitted: [5], rejected: [4]);
    checks({'minimum': 3, 'exclusiveMinimum': 5}, admitted: [6], rejected: [5]);
    checks({'maximum': 3, 'exclusiveMaximum': 3}, admitted: [2], rejected: [3]);
    checks({'maximum': 3, 'exclusiveMaximum': 5}, admitted: [3], rejected: [4]);
    checks({'maximum': 5, 'exclusiveMaximum': 3}, admitted: [2], rejected: [3]);
  });

  test('in 3.0 a boolean makes a bound exclusive', () {
    checks(
      {'minimum': 1, 'exclusiveMinimum': true, 'maximum': 3},
      admitted: [2, 3],
      rejected: [1, 4],
      version: OasVersion.v30,
    );
    checks(
      {'minimum': 1, 'maximum': 3, 'exclusiveMaximum': true},
      admitted: [1, 2],
      rejected: [0, 3],
      version: OasVersion.v30,
    );
    checks(
      {'minimum': 1, 'exclusiveMinimum': false},
      admitted: [1],
      rejected: [0],
      version: OasVersion.v30,
    );
  });

  test('multipleOf compares decimals', () {
    checks({'multipleOf': 0.1}, admitted: [0.3, 1, 0], rejected: [0.35]);
    checks({'multipleOf': 1e-7}, admitted: [3e-7, 1], rejected: [1.5e-7]);
    checks({'multipleOf': 1e21}, admitted: [2e21, 0], rejected: [1.5e21, 1]);
    checks({'multipleOf': 7}, admitted: [14, -7], rejected: [8]);
    // One that is not positive says nothing.
    checks({'multipleOf': 0}, admitted: [1, 0]);
  });

  test('a keyword of one kind asks only of values of that kind', () {
    const others = [true, null, <String, Object?>{}];
    checks(
      {'minLength': 9, 'pattern': 'z'},
      admitted: [1, <Object?>[], ...others],
      rejected: ['a'],
    );
    checks(
      {'minimum': 9, 'multipleOf': 5},
      admitted: ['a', <Object?>[], ...others],
      rejected: [1, 11],
    );
    checks({'minItems': 9}, admitted: ['a', 1, ...others], rejected: [[]]);
  });

  test('a schema without such keywords checks no value', () {
    expect(valueCheck({'type': 'string'}, OasVersion.v31), isNull);
    for (final MapEntry(:key, value: (value, rejected)) in {
      'minLength': (2, 'a'),
      'maxLength': (0, 'a'),
      'pattern': ('b', 'a'),
      'minimum': (2, 1),
      'maximum': (0, 1),
      'exclusiveMinimum': (1, 1),
      'exclusiveMaximum': (1, 1),
      'multipleOf': (2, 1),
      'minItems': (2, [1]),
      'maxItems': (0, [1]),
    }.entries) {
      final check = valueCheck({key: value}, OasVersion.v31);
      expect(check, isNotNull, reason: key);
      expect(check!(rejected), isFalse, reason: key);
    }
  });

  test('which kinds have a value that passes', () {
    for (final (schema, strings, numbers, integers) in [
      (<String, Object?>{}, true, true, true),
      ({'minLength': 3, 'maxLength': 2}, false, true, true),
      ({'minLength': 2, 'maxLength': 2}, true, true, true),
      ({'maxLength': 0}, true, true, true),
      ({'maxLength': 0, 'pattern': '.'}, false, true, true),
      ({'minimum': 2, 'maximum': 1}, true, false, false),
      ({'minimum': 1, 'maximum': 1}, true, true, true),
      ({'minimum': 1, 'exclusiveMaximum': 1}, true, false, false),
      ({'exclusiveMinimum': 1, 'exclusiveMaximum': 2}, true, true, false),
      ({'minimum': 1.2, 'maximum': 1.8}, true, true, false),
      ({'minimum': 1, 'maximum': 3, 'multipleOf': 5}, true, false, false),
      ({'minimum': 1, 'maximum': 3, 'multipleOf': 2.5}, true, true, false),
      ({'minimum': 5}, true, true, true),
      ({'maximum': 5}, true, true, true),
    ]) {
      final pass = passing(schema, OasVersion.v31);
      expect(
        (pass.strings, pass.numbers, pass.integers),
        (strings, numbers, integers),
        reason: '$schema',
      );
    }
  });

  test('the one number bounds and multipleOf admit', () {
    for (final (schema, number, integer) in [
      ({'minimum': 1, 'maximum': 1}, 1, 1),
      ({'minimum': 1.5, 'maximum': 1.5}, 1.5, null),
      ({'minimum': 1, 'maximum': 2}, null, null),
      ({'exclusiveMinimum': 4, 'exclusiveMaximum': 6}, null, 5),
      ({'exclusiveMinimum': 1, 'maximum': 2}, null, 2),
      ({'minimum': 1, 'exclusiveMaximum': 2}, null, 1),
      ({'exclusiveMinimum': 1, 'exclusiveMaximum': 2}, null, null),
      ({'minimum': 1, 'maximum': 10, 'multipleOf': 7}, 7, 7),
      ({'minimum': 0, 'maximum': 10, 'multipleOf': 7}, null, null),
      ({'minimum': 7, 'maximum': 14, 'multipleOf': 7}, null, null),
      ({'minimum': 7, 'exclusiveMaximum': 14, 'multipleOf': 7}, 7, 7),
      ({'exclusiveMinimum': 7, 'maximum': 14, 'multipleOf': 7}, 14, 14),
      ({'minimum': -10, 'maximum': -1, 'multipleOf': 7}, -7, -7),
      ({'minimum': 0.1, 'maximum': 0.2, 'multipleOf': 0.15}, 0.15, null),
      ({'minimum': 1, 'maximum': 9, 'multipleOf': 2.5}, null, 5),
      ({'minimum': 1, 'maximum': 1, 'multipleOf': 0.5}, 1, 1),
      ({'minimum': 1, 'maximum': 1, 'multipleOf': 2}, null, null),
      // One that is not positive asks nothing.
      ({'minimum': 1, 'maximum': 1, 'multipleOf': 0}, 1, 1),
      ({'minimum': 1}, null, null),
      ({'maximum': 1}, null, null),
    ]) {
      expect(
        onlyNumber(schema, OasVersion.v31, integers: false),
        number,
        reason: '$schema, of the numbers',
      );
      expect(
        onlyNumber(schema, OasVersion.v31, integers: true),
        integer,
        reason: '$schema, of the integers',
      );
    }
  });

  test('a count is an integer that is not negative', () {
    for (final (value, count) in [
      (0, 0),
      (3, 3),
      (3.0, 3),
      (1.5, null),
      (-1, null),
      (-1.0, null),
      (double.infinity, null),
      ('1', null),
      (null, null),
    ]) {
      expect(countOf(value), count, reason: '$value');
    }
  });
}
