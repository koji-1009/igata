// What Stage 1 keeps of schemas, read apart from documents: sets of values,
// JSON values compared and written, constraints met, the lengths and counts
// of arrays and objects, and what decoding checks.
import 'package:igata/src/diagnostics.dart';
import 'package:igata/src/ir/nominal_ir.dart';
import 'package:igata/src/ir/semantics_ir.dart';
import 'package:igata/src/ir/value_sets.dart';
import 'package:igata/src/loader/document.dart';
import 'package:igata/src/loader/json_parser.dart';
import 'package:test/test.dart';

/// The names of [kinds].
String kindsText(int kinds) => [
  if (kinds & Kind.nul != 0) 'null',
  if (kinds & Kind.boolean != 0) 'boolean',
  if (kinds & Kind.integer != 0) 'integer',
  if (kinds & Kind.fraction != 0) 'fraction',
  if (kinds & Kind.string != 0) 'string',
  if (kinds & Kind.array != 0) 'array',
  if (kinds & Kind.object != 0) 'object',
].join(' ');

/// [lengths] as `min..max`.
String lengthsText(Lengths? lengths) =>
    lengths == null ? 'none' : '${lengths.min}..${lengths.max ?? ''}';

/// [keys] as `+present -absent key: values`.
String keysText(Keys? keys) => keys == null
    ? 'none'
    : [
        for (final k in keys.present) '+$k',
        for (final k in keys.absent) '-$k',
        for (final MapEntry(:key, :value) in keys.values.entries)
          '$key: ${setText(value)}',
      ].join(' ');

/// [set] as its kinds, values, lengths and keys; `unsaid` for `null`.
String setText(ValueSet? set) => set == null
    ? 'unsaid'
    : [
        '(${kindsText(set.kinds)})',
        if (set.values.isNotEmpty) jsonText(set.values),
        if (set.arrays case final arrays?) lengthsText(arrays),
        if (set.objects case final objects?) '{${keysText(objects)}}',
      ].join(' ');

/// The node of `/x[i]` in a document whose `x` is [items] (JSON).
List<Node> nodes(List<String> items) {
  final x = Document.parse(
    '{"openapi": "3.1.0", "x": [${items.join(', ')}]}',
    DocumentSource(url: Uri.parse('file:///api/openapi.json')),
    Diagnostics(),
  ).root.child('x');
  return [for (var i = 0; i < items.length; i++) x.child('$i')];
}

void main() {
  test('lengths met and joined', () {
    for (final (a, b, met, joined) in [
      (const Lengths(1, 3), const Lengths(2, null), '2..3', '1..'),
      (const Lengths(1, 3), const Lengths(2, 5), '2..3', '1..5'),
      (const Lengths(1, 5), const Lengths(2, 3), '2..3', '1..5'),
      (const Lengths(0, 2), const Lengths(2, 4), '2..2', '0..4'),
      (const Lengths(0, 1), const Lengths(2, 3), 'none', '0..3'),
      (const Lengths(0, 1), const Lengths(3, 4), 'none', 'none'),
      (const Lengths(0, 1), const Lengths(3, null), 'none', 'none'),
      (const Lengths(2, null), const Lengths(4, null), '4..', '2..'),
    ]) {
      for (final (x, y) in [(a, b), (b, a)]) {
        final reason = '${lengthsText(x)} and ${lengthsText(y)}';
        expect(lengthsText(x.meet(y)), met, reason: reason);
        expect(lengthsText(x.join(y)), joined, reason: reason);
      }
    }
    expect(
      [for (var n = 0; n < 5; n++) const Lengths(1, 3).admits(n)],
      [false, true, true, true, false],
    );
    expect(const Lengths(1, null).admits(9), isTrue);
  });

  test('objects by keys met and joined', () {
    final strings = ValueSet(kinds: Kind.string);
    final numbers = ValueSet(kinds: Kind.number);
    // With the key and without it, alike otherwise: every object.
    expect(keysText(const Keys({'a'}, {}).join(const Keys({}, {'a'}))), '');
    expect(
      keysText(Keys({'a'}, {}, {'a': strings}).join(const Keys({}, {'a'}))),
      'a: (string)',
    );
    expect(
      keysText(const Keys({}, {'a'}).join(Keys({'a'}, {}, {'a': strings}))),
      'a: (string)',
    );
    expect(
      keysText(const Keys({'a', 'b'}, {}).join(const Keys({'b'}, {'a'}))),
      '+b',
    );
    expect(
      keysText(const Keys({'a', 'b'}, {}).join(const Keys({}, {'a'}))),
      'none',
    );
    expect(keysText(const Keys({'a'}, {}).join(const Keys({'b'}, {}))), 'none');
    // Met: a key whose values are of neither is absent.
    expect(
      keysText(
        Keys({'b'}, {}, {'a': strings}).meet(Keys({}, {}, {'a': numbers})),
      ),
      '+b -a',
    );
    expect(
      keysText(Keys({'a'}, {}, {'a': strings}).meet(const Keys({}, {'a'}))),
      'none',
    );
    expect(keysText(Keys.of({'b'}, {}, {'a': ValueSet.all})), '+b');

    final keys = Keys({'a'}, {'b'}, {'a': strings, 'c': numbers});
    expect(keys.admits({'a': 'x'}), isTrue);
    expect(keys.admits({'a': 'x', 'c': 1}), isTrue);
    expect(keys.admits({'a': 'x', 'c': 'y'}), isFalse);
    expect(keys.admits({'a': 1}), isFalse);
    expect(keys.admits({'c': 1}), isFalse);
    expect(keys.admits({'a': 'x', 'b': 1}), isFalse);
  });

  group('sets of values', () {
    test('are written in their plainest form', () {
      expect(setText(ValueSet(values: [null, 'a', 'a'])), '(null) ["a"]');
      expect(setText(ValueSet(values: [true])), '() [true]');
      expect(setText(ValueSet(values: [true, false])), '(boolean)');
      expect(setText(ValueSet(arrays: Lengths.all)), '(array)');
      expect(setText(ValueSet(objects: Keys.all)), '(object)');
      expect(
        setText(
          ValueSet(
            kinds: Kind.string,
            values: [
              'a',
              1,
              <Object?>[],
              <Object?>[1],
            ],
            arrays: const Lengths(1, null),
          ),
        ),
        '(string) [1, []] 1..',
      );
      expect(
        setText(
          ValueSet(
            values: [
              <String, Object?>{},
              <String, Object?>{'a': 1},
            ],
            objects: const Keys({'a'}, {}),
          ),
        ),
        '() [{}] {+a}',
      );
      expect(
        setText(ValueSet(kinds: Kind.array, arrays: const Lengths(1, 2))),
        '(array)',
      );
      expect(
        setText(ValueSet(kinds: Kind.object, objects: const Keys({'a'}, {}))),
        '(object)',
      );
    });

    test('are joined where a set says it', () {
      final short = ValueSet(arrays: const Lengths(0, 1));
      final long = ValueSet(arrays: const Lengths(3, null));
      final some = ValueSet(arrays: const Lengths(2, null));
      final withA = ValueSet(objects: const Keys({'a'}, {}));
      final withoutA = ValueSet(objects: const Keys({}, {'a'}));
      final withB = ValueSet(objects: const Keys({'b'}, {}));
      expect(setText(short.union(some)), '(array)');
      expect(setText(short.union(long)), 'unsaid');
      expect(setText(short.union(ValueSet(kinds: Kind.array))), '(array)');
      expect(setText(short.union(withA)), '() 0..1 {+a}');
      expect(setText(withA.union(short)), '() 0..1 {+a}');
      expect(setText(withA.union(withoutA)), '(object)');
      expect(setText(withA.union(withB)), 'unsaid');
      expect(setText(withA.union(ValueSet(kinds: Kind.object))), '(object)');
      expect(
        setText(ValueSet(values: ['a']).union(ValueSet(values: ['b', 'a']))),
        '() ["a", "b"]',
      );
      expect(setText(unionOfSets([])), '()');
      expect(setText(unionOfSets([short, long])), 'unsaid');
    });

    test('are met', () {
      final set = ValueSet(
        kinds: Kind.string,
        values: [1, 2],
        arrays: const Lengths(1, 3),
        objects: const Keys({'a'}, {}),
      );
      expect(setText(set.intersect(ValueSet.all)), setText(set));
      expect(setText(ValueSet.all.intersect(set)), setText(set));
      expect(setText(set.intersect(ValueSet.none)), '()');
      expect(
        setText(set.intersect(ValueSet(values: [2, 'x', 3]))),
        '() [2, "x"]',
      );
      expect(
        setText(set.intersect(ValueSet(arrays: const Lengths(2, null)))),
        '() 2..3',
      );
      expect(
        setText(set.intersect(ValueSet(objects: const Keys({}, {'b'})))),
        '() {+a -b}',
      );
      expect(setText(set.within(Kind.array)), '() 1..3');
    });

    test('say what is in them', () {
      final set = ValueSet(
        kinds: Kind.string,
        values: [1],
        arrays: const Lengths(1, 2),
        objects: const Keys({'a'}, {}),
      );
      expect(kindsText(set.kindsOf), 'integer string array object');
      for (final (value, contained) in [
        ('a', true),
        (1, true),
        (2, false),
        (null, false),
        (<Object?>[1], true),
        (<Object?>[], false),
        (<String, Object?>{'a': null}, true),
        (<String, Object?>{}, false),
      ]) {
        expect(set.contains(value), contained, reason: jsonText(value));
      }
      expect(set.isEmpty, isFalse);
      expect(ValueSet().isEmpty, isTrue);
      expect(ValueSet(arrays: const Lengths(1, 2)).isEmpty, isFalse);
      expect(ValueSet(objects: const Keys({'a'}, {})).isEmpty, isFalse);
      expect(ValueSet(values: [1]).isEmpty, isFalse);
    });

    test('are those a type or a list leaves', () {
      expect(
        setText(otherKinds('number')),
        '(null boolean string array object)',
      );
      expect(
        setText(otherKinds(['string', 'null'])),
        '(boolean integer fraction array object)',
      );
      expect(setText(otherKinds('text')), '()');
      expect(
        setText(unlisted([null, true])),
        '(integer fraction string array object) [false]',
      );
      expect(
        setText(unlisted([false])),
        '(null integer fraction string array object) [true]',
      );
      expect(setText(unlisted(['a'])), 'unsaid');
    });
  });

  test('JSON values are written as JSON', () {
    for (final (source, text) in [
      ('null', 'null'),
      ('true', 'true'),
      ('12', '12'),
      ('1.0', '1.0'),
      ('-1.5', '-1.5'),
      ('1e400', '1e400'),
      ('"a b"', '"a b"'),
      (r'"a\"b\\c"', r'"a\"b\\c"'),
      (r'"\n\u0001 "', r'"\n\u0001 "'),
      (r'"\ud800"', r'"\ud800"'),
      ('"😀"', '"😀"'),
      (r'{"a\"": [1, "b"], "c": {}}', r'{"a\"": [1, "b"], "c": {}}'),
    ]) {
      expect(jsonText(parseJson(source)), text, reason: source);
    }
  });

  group('constraints of two schemas', () {
    Doc doc(Map<String, Object?> constraints) => Doc(constraints: constraints);

    test('of one value: the ones that admit fewest', () {
      for (final (a, b, met) in <(Object, Object, Object)>[
        ({'minimum': 1}, {'minimum': 2}, {'minimum': 2}),
        (
          {'exclusiveMinimum': 1},
          {'exclusiveMinimum': 0.5},
          {'exclusiveMinimum': 1},
        ),
        ({'minLength': 1}, {'minLength': 2}, {'minLength': 2}),
        ({'minItems': 1}, {'minItems': 2}, {'minItems': 2}),
        ({'minProperties': 1}, {'minProperties': 2}, {'minProperties': 2}),
        ({'maximum': 1}, {'maximum': 2}, {'maximum': 1}),
        ({'maxLength': 1}, {'maxLength': 2}, {'maxLength': 1}),
        ({'uniqueItems': true}, {'uniqueItems': true}, {'uniqueItems': true}),
        ({'minimum': 1}, {'maximum': 2}, {'minimum': 1, 'maximum': 2}),
        (
          {
            'pattern': ['a', 'b'],
          },
          {
            'pattern': ['b', 'c'],
          },
          {
            'pattern': unorderedEquals(['a', 'b', 'c']),
          },
        ),
        (<String, Object?>{}, {'minimum': 1}, {'minimum': 1}),
      ]) {
        final x = doc((a as Map).cast());
        final y = doc((b as Map).cast());
        expect(x.orElse(y).constraints, met, reason: '$a and $b');
        expect(y.orElse(x).constraints, met, reason: '$b and $a');
      }
    });

    test('of a value of either: the ones that admit most', () {
      for (final (a, b, either) in <(Object, Object, Object)>[
        ({'minimum': 1}, {'minimum': 2}, {'minimum': 1}),
        ({'maximum': 1}, {'maximum': 2}, {'maximum': 2}),
        ({'minimum': 1}, {'maximum': 2}, isEmpty),
        ({'minimum': 1}, <String, Object?>{}, isEmpty),
        ({'uniqueItems': true}, {'uniqueItems': true}, {'uniqueItems': true}),
        (
          {
            'pattern': ['a', 'b'],
          },
          {
            'pattern': ['b', 'c'],
          },
          {
            'pattern': ['b'],
          },
        ),
        (
          {
            'pattern': ['a'],
          },
          {
            'pattern': ['b'],
          },
          isEmpty,
        ),
      ]) {
        final x = doc((a as Map).cast());
        final y = doc((b as Map).cast());
        expect(x.either(y).constraints, either, reason: '$a or $b');
        expect(y.either(x).constraints, either, reason: '$b or $a');
      }
    });

    test('annotations: the first that has one', () {
      const a = Doc(title: 'a', hasDefault: true);
      const b = Doc(
        title: 'b',
        description: 'd',
        deprecated: true,
        hasDefault: true,
        defaultValue: 1,
      );
      final both = a.orElse(b);
      expect(
        (both.title, both.description, both.deprecated, both.defaultValue),
        ('a', 'd', true, null),
      );
      expect(const Doc().orElse(b).defaultValue, 1);
    });
  });

  test('how many items of a prefix the lengths of an array leave', () {
    (int, bool, bool)? typed(
      int prefix, {
      bool closed = false,
      int? minItems,
      int? maxItems,
      int? min,
      int? max,
    }) => ArrayFacet(
      prefix: List.filled(prefix, const []),
      closed: closed,
      minItems: minItems,
      maxItems: maxItems,
    ).typedLengths(min, max);

    // How many at most, whether no item is past them, whether each has all.
    expect(typed(3), (3, false, false));
    expect(typed(3, minItems: 3), (3, false, false));
    expect(typed(3, maxItems: 4), (3, false, false));
    expect(typed(3, closed: true), (3, true, false));
    expect(typed(3, closed: true, minItems: 3), (3, true, true));
    expect(typed(3, closed: true, minItems: 4), isNull);
    expect(typed(3, closed: true, maxItems: 4), (3, true, false));
    expect(typed(3, maxItems: 2), (2, true, false));
    expect(typed(3, maxItems: 2, minItems: 2), (2, true, true));
    expect(typed(3, maxItems: 2, minItems: 3), isNull);
    expect(typed(3, maxItems: 5, minItems: 6), isNull);
    expect(typed(3, maxItems: 5, minItems: 5), (3, false, false));
    // Lengths said beside its own: those of both.
    expect(typed(3, maxItems: 3, max: 2), (2, true, false));
    expect(typed(3, maxItems: 2, max: 3), (2, true, false));
    expect(typed(3, minItems: 1, min: 2, max: 2), (2, true, true));
    expect(typed(3, minItems: 2, min: 1, max: 2), (2, true, true));
  });

  group('an object facet', () {
    /// The cases of `counted` for [keys], as `+required -absent` each, then
    /// `closes` and the keywords not read.
    List<String>? cases(
      List<String> keys, {
      Set<String> required = const {},
      bool closed = false,
      int? min,
      int? max,
    }) {
      final at = nodes(['1', '2']);
      final counted = ObjectFacet(
        closed: closed,
        allowed: closed ? keys.toSet() : null,
        minProperties: min,
        minPropertiesAt: at[0],
        maxProperties: max,
        maxPropertiesAt: at[1],
      ).counted(keys, required);
      if (counted == null) return null;
      return [
        for (final c in counted.cases)
          [
            for (final k in c.required) '+$k',
            for (final k in c.absent) '-$k',
          ].join(' '),
        if (counted.closes) 'closes',
        for (final (keyword, _) in counted.unread) 'unread $keyword',
      ];
    }

    test('says which keys its counts leave', () {
      const abc = ['a', 'b', 'c'];
      expect(cases(abc), ['']);
      expect(cases(abc, max: 3), ['']);
      expect(cases(abc, max: 2), ['-c', '-b', '-a']);
      expect(cases(abc, required: {'a'}, max: 2), ['-c', '-b']);
      expect(cases(abc, required: {'a'}, max: 1), ['-b -c', 'closes']);
      expect(cases(abc, required: {'a'}, max: 1, closed: true), ['-b -c']);
      // An open object may have other keys: it has no fewest of these.
      expect(cases(abc, min: 2), ['']);
      expect(cases(abc, min: 2, closed: true), ['+a +b', '+a +c', '+b +c']);
      expect(cases(abc, required: {'a'}, min: 2, closed: true), ['+b', '+c']);
      expect(cases(abc, required: {'a'}, min: 1, closed: true), ['']);
      expect(cases(['a', 'b'], min: 1, max: 1, closed: true), [
        '+a -b',
        '+b -a',
      ]);
      expect(cases(abc, min: 4, closed: true), isNull);
      expect(cases(abc, min: 3, closed: true), ['+a +b +c']);
      expect(cases(abc, required: {'a', 'b'}, max: 1), isNull);
      expect(cases(abc, min: 2, max: 1), isNull);
    });

    test('says up to 1000 cases of its counts', () {
      List<String> keys(int n) => [for (var i = 0; i < n; i++) 'k$i'];
      // As many as there are sets of 2 of 45 (990) and of 46 (1035).
      expect(cases(keys(45), min: 2, closed: true), hasLength(990));
      expect(cases(keys(46), min: 2, closed: true), [
        '',
        'unread minProperties',
      ]);
      expect(cases(keys(45), max: 2), hasLength(990));
      expect(cases(keys(46), max: 2), ['', 'unread maxProperties']);
      expect(cases(keys(1000), min: 1, closed: true), hasLength(1000));
      expect(cases(keys(1001), min: 1, closed: true), hasLength(2));
    });

    test('met with another gives its keys the other values', () {
      final [text, number, no] = nodes(['{"a": 1}', '{"b": 2}', '{"c": 3}']);
      List<Node> of(ObjectFacet o, String key) => o.properties[key]!.schemas;

      final open = ObjectFacet(
        properties: {
          'x': PropertyFacet([text]),
          'y-z': PropertyFacet([text]),
        },
      );
      // `additionalProperties` of one types the keys the other declares, and
      // a pattern of it those it matches.
      final others = ObjectFacet(additional: [number], patterns: [('^y-', no)]);
      for (final met in [
        mergeObjects(open, others),
        mergeObjects(others, open),
      ]) {
        expect(of(met, 'x'), unorderedEquals([text, number]));
        expect(of(met, 'y-z'), unorderedEquals([text, no]));
      }
      // A key both declare has the schemas of both alone, each once.
      final both = mergeObjects(
        open,
        ObjectFacet(
          properties: {
            'x': PropertyFacet([text, number]),
          },
          additional: [no],
        ),
      );
      expect(of(both, 'x'), [text, number]);

      // A key a pattern of one matches has the other's additional values.
      final patterned = ObjectFacet(patterns: [('^y-', text)]);
      final typed = ObjectFacet(additional: [number]);
      for (final met in [
        mergeObjects(patterned, typed),
        mergeObjects(typed, patterned),
      ]) {
        expect(met.patterns, [('^y-', text), ('^y-', number)]);
      }
    });

    test('met with another has the counts that admit fewest', () {
      final at = nodes(['1', '2', '3', '4']);
      ObjectFacet counts(int? min, int? max, int from) => ObjectFacet(
        minProperties: min,
        minPropertiesAt: min == null ? null : at[from],
        maxProperties: max,
        maxPropertiesAt: max == null ? null : at[from + 1],
      );
      void check(
        ObjectFacet a,
        ObjectFacet b,
        (int?, Node?) min,
        (int?, Node?) max,
      ) {
        final met = mergeObjects(a, b);
        expect((met.minProperties, met.minPropertiesAt), min);
        expect((met.maxProperties, met.maxPropertiesAt), max);
      }

      check(counts(1, 5, 0), counts(2, 4, 2), (2, at[2]), (4, at[3]));
      check(counts(2, 4, 0), counts(1, 5, 2), (2, at[0]), (4, at[1]));
      check(counts(1, 5, 0), counts(1, 5, 2), (1, at[0]), (5, at[1]));
      check(counts(null, null, 0), counts(1, 5, 2), (1, at[2]), (5, at[3]));
      check(counts(1, 5, 0), counts(null, null, 2), (1, at[0]), (5, at[1]));
    });
  });

  group('what decoding checks', () {
    const any = DecodeShape.any;

    test('is within what else checks less', () {
      for (final (a, b, within) in [
        (any, any, true),
        (const DecodeShape(kinds: Kind.string), any, true),
        (any, const DecodeShape(kinds: Kind.string), false),
        (const DecodeShape(required: {'a', 'b'}), _requiresA, true),
        (const DecodeShape(required: {'b'}), _requiresA, false),
        (_fixesA, const DecodeShape(fixed: {'a': 1}), true),
        (const DecodeShape(fixed: {'a': 2}), _fixesA, false),
        (const DecodeShape(fixed: {'b': 1}), _fixesA, false),
        (any, _fixesA, false),
        (const DecodeShape(allowed: {'a'}), _allowsAB, true),
        (const DecodeShape(allowed: {'a', 'c'}), _allowsAB, false),
        (any, _allowsAB, false),
        (any, _forbidsA, false),
        (_forbidsA, _forbidsA, true),
        (_allowsAB, _forbidsA, false),
        (const DecodeShape(allowed: {'b'}), _forbidsA, true),
        (const DecodeShape(literals: ['a']), _lists, true),
        (const DecodeShape(literals: ['a', 'c']), _lists, false),
        (const DecodeShape(literals: ['c']), _lists, false),
        (any, _lists, false),
        (_lists, any, true),
      ]) {
        expect(a.within(b), within, reason: '${_text(a)} in ${_text(b)}');
      }
    });

    test('is apart where no object passes both', () {
      for (final (a, b, apart) in [
        (any, any, false),
        (_fixesA, const DecodeShape(fixed: {'a': 2}), true),
        (_fixesA, const DecodeShape(fixed: {'a': 1}), false),
        (_fixesA, const DecodeShape(fixed: {'b': 2}), false),
        (_fixesA, const DecodeShape(fixed: {'a': 1, 'b': 2}), false),
        (_requiresA, _forbidsA, true),
        (_requiresA, const DecodeShape(allowed: {'b'}), true),
        (_requiresA, _allowsAB, false),
        (const DecodeShape(required: {'b', 'c'}), _allowsAB, true),
        (_forbidsA, _allowsAB, false),
      ]) {
        final reason = '${_text(a)} and ${_text(b)}';
        expect(a.apart(b), apart, reason: reason);
        expect(b.apart(a), apart, reason: reason);
      }
    });
  });
}

const _requiresA = DecodeShape(required: {'a'});
const _fixesA = DecodeShape(fixed: {'a': 1});
const _allowsAB = DecodeShape(allowed: {'a', 'b'});
const _forbidsA = DecodeShape(forbidden: {'a'});
const _lists = DecodeShape(literals: ['a', 'b']);

/// The checks of [s], for a failure.
String _text(DecodeShape s) =>
    '(${kindsText(s.kinds)}, required ${s.required}, allowed ${s.allowed}, '
    'fixed ${s.fixed}, literals ${s.literals}, forbidden ${s.forbidden})';
