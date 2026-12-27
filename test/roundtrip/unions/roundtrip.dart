import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// A response of status 200 whose body is [json].
IgataRawResponse ok(String json) => IgataRawResponse(
  statusCode: 200,
  body: Uint8List.fromList(utf8.encode(json)),
);

/// The bag [json] decodes to.
Bag decode(String json) =>
    const EchoBagOperation().decodeResponse(ok(json)).dataOrThrow;

/// The JSON value [bag] encodes to.
Object? encode(Bag bag) => jsonDecode(
  utf8.decode(EchoBagOperation(body: bag).toRawRequest(null).body!),
);

/// Why decoding [json] fails: where, and what is expected there.
String failure(String json) {
  try {
    decode(json);
  } on IgataResponseBodyException catch (e) {
    return e.message;
  }
  fail('$json decoded');
}

void main() {
  group('a value is the variant that admits it', () {
    test('by its kind', () {
      expect(decode('{"scalar": "a"}').scalar, const ScalarString('a'));
      expect(decode('{"scalar": 1}').scalar, const ScalarInt(1));
      expect(decode('{"scalar": 1.0}').scalar, const ScalarInt(1));
      expect(decode('{"scalar": true}').scalar, const ScalarBool(true));
      expect(
        decode('{"words": ["a", "b"]}').words,
        const WordsStringList(['a', 'b']),
      );
      expect(decode('{"words": "a"}').words, const WordsString('a'));
      expect(decode('{"label": "bug"}').label, LabelString.bug);
    });

    test('by the discriminator', () {
      expect(
        decode('{"shape": {"kind": "circle", "radius": 1}}').shape,
        const Circle(kind: 'circle', radius: 1),
      );
      expect(
        decode('{"shape": {"kind": "square", "side": 2}}').shape,
        const Square(kind: 'square', side: 2),
      );
    });

    test('by the mapping where it names a member whose class is that of '
        'another', () {
      expect(
        decode('{"sign": {"kind": "plain", "text": "a"}}').sign,
        const Board(kind: 'plain', text: 'a'),
      );
    });

    test('by the keys it has where the mapping names no member', () {
      expect(
        decode('{"shape": {"kind": "triangle", "side": 2}}').shape,
        const Square(kind: 'triangle', side: 2),
      );
    });

    test('by the others where the member the value names fails', () {
      // The discriminator does not change what the schema accepts.
      expect(
        decode('{"shape": {"kind": "circle", "side": 2}}').shape,
        const Square(kind: 'circle', side: 2),
      );
      expect(
        decode('{"shape": {"kind": "square", "radius": 1}}').shape,
        const Circle(kind: 'square', radius: 1),
      );
    });

    test('by the keys each member requires', () {
      expect(
        decode('{"choice": {"a": "x"}}').choice,
        const ChoiceObject1(a: 'x'),
      );
      expect(
        decode('{"choice": {"b": "y"}}').choice,
        const ChoiceObject2(b: 'y'),
      );
      expect(decode('{"pet": {"meow": true}}').pet, const Cat(meow: true));
      expect(decode('{"pet": {"bark": false}}').pet, const Dog(bark: false));
    });

    test(
      'a list of members is a list of the union, under every serializer',
      () {
        // Under equatable the union implements Equatable too, so the members'
        // types have the union as their one nearest supertype.
        final pets = [const Cat(meow: true), const Dog(bark: false)];
        final List<Pet> typed = pets;
        expect(typed, hasLength(2));
        final pet = typed.length > 1
            ? const Cat(meow: true)
            : const Dog(bark: true);
        final Pet one = pet;
        expect(one, const Cat(meow: true));
      },
    );

    test('by trying the members in order', () {
      expect(decode('{"value": {"v": 1}}').value, const ValueObject1(v: 1));
      expect(decode('{"value": {"v": "x"}}').value, const ValueObject2(v: 'x'));
    });

    test('by trying the most specific member first', () {
      expect(
        decode('{"figure": {"kind": "k", "side": 1}}').figure,
        const FigureObject2(kind: 'k', side: 1),
      );
      expect(
        decode('{"figure": {"kind": "k", "side": 1, "x": 2}}').figure,
        const FigureObject1(kind: 'k'),
      );
      expect(
        decode('{"figure": {"kind": "k", "radius": 2}}').figure,
        const FigureObject3(kind: 'k', radius: 2),
      );
    });

    test('by the member of a union it holds that admits it', () {
      expect(
        decode('{"target": {"name": "a", "size": 1}}').target,
        const IgataPresent<Target?>(Team(name: 'a', size: 1)),
      );
      expect(
        decode('{"target": {"name": "a"}}').target,
        const IgataPresent<Target?>(User(name: 'a')),
      );
    });

    test('by it where the union is held: by another name, or in itself', () {
      for (final json in [
        {
          'owner': {'name': 'a', 'size': 1},
        },
        {
          'owner': {'name': 'a'},
        },
        {
          'members': [
            {'name': 'a', 'size': 1},
            {'name': 'a'},
            [
              {'name': 'a', 'size': 1},
            ],
          ],
        },
      ]) {
        expect(encode(decode(jsonEncode(json))), json);
      }
    });

    test('by the keys of an object before a union that takes a string too', () {
      // The objects of Named take it too, without its email.
      final json = {
        'contact': {'name': 'a', 'email': 'e'},
      };
      expect(encode(decode(jsonEncode(json))), json);
      expect(
        decode('{"contact": {"name": "a", "size": 1}}').contact,
        const NamedObject2(name: 'a'),
      );
    });

    test('by the keys each member requires where each may be null', () {
      final json = {
        'guest': {'name': 'a', 'size': 1},
      };
      expect(encode(decode(jsonEncode(json))), json);
    });

    test('by the keys the union of a property of it allows', () {
      expect(
        decode('{"rule": {"target": {"name": "a", "size": 1}}}').rule,
        const TeamRule(target: Team(name: 'a', size: 1)),
      );
      expect(
        decode('{"rule": {"target": {"name": "a"}}}').rule,
        const UserRule(target: User(name: 'a')),
      );
    });

    test('by the others where the value has a key the union it names does not '
        'allow', () {
      expect(
        decode('{"message": {"kind": "text", "url": "u"}}').message,
        const Link(kind: 'text', url: 'u'),
      );
      expect(
        decode('{"message": {"kind": "text", "text": "t"}}').message,
        const Text(kind: 'text', text: 't'),
      );
    });

    test('by the keys of a union in it that is made while it is', () {
      for (final json in [
        {
          'stock': {'id': 'a', 'size': 's'},
        },
        {
          'stock': {'id': 'a', 'color': 'c'},
        },
        {
          'stock': {'id': 'a', 'none': 1},
        },
      ]) {
        expect(encode(decode(jsonEncode(json))), json);
      }
    });

    test('by the values it lists before a union that has every one', () {
      expect(
        decode('{"code": "one"}').code,
        const IgataPresent<Code?>(Known.one),
      );
    });

    test('by the numbers it lists, with a fraction or without', () {
      expect(decode('{"rate": 1.5}').rate, RateNum.$1_5);
      expect(decode('{"rate": 2}').rate, RateNum.$2);
      expect(decode('{"rate": 2.0}').rate, RateNum.$2);
      expect(decode('{"rate": 3}').rate, const RateInt(3));
    });

    test('by the keys its counts leave', () {
      expect(
        decode('{"counted": {"a": "x"}}').counted,
        const CountedObject1(a: 'x'),
      );
      expect(
        decode('{"counted": {"b": "y"}}').counted,
        const CountedObject2(b: 'y'),
      );
    });

    test('or null', () {
      expect(decode('{}').maybe, const IgataOmitted<Shape?>());
      expect(decode('{"maybe": null}').maybe, const IgataPresent<Shape?>(null));
      expect(
        decode('{"maybe": {"kind": "circle", "radius": 2}}').maybe,
        const IgataPresent<Shape?>(Circle(kind: 'circle', radius: 2)),
      );
    });

    test('of anyOf, the first that admits it, without the keys of others', () {
      final bag = decode('{"pet": {"meow": true, "bark": true}}');
      expect(bag.pet, const Cat(meow: true));
      expect(encode(bag), {
        'pet': {'meow': true},
      });
    });
  });

  group('JSON the schema admits decodes and encodes to the same JSON', () {
    for (final json in [
      '{"scalar": "a", "words": ["a", "b"], "choice": {"a": "x"}, '
          '"pet": {"meow": true}, "value": {"v": 1}, "maybe": null}',
      '{"scalar": 1, "words": "w", "choice": {"b": "y"}, '
          '"pet": {"bark": false}, "value": {"v": "x"}, '
          '"shape": {"kind": "circle", "radius": 1.5}}',
      '{"scalar": false, "shape": {"kind": "triangle", "side": 2}, '
          '"maybe": {"kind": "square", "side": 3}, "counted": {"b": "y"}}',
    ]) {
      test(json, () => expect(encode(decode(json)), jsonDecode(json)));
    }
  });

  test('values made in Dart encode as their variants say', () {
    expect(
      encode(
        const Bag(
          scalar: ScalarBool(true),
          shape: Square(kind: 'square', side: 1),
          choice: ChoiceObject2(b: 'b'),
          pet: Dog(bark: true),
          value: ValueObject2(v: 'v'),
          words: WordsStringList([]),
          maybe: IgataPresent(null),
        ),
      ),
      {
        'scalar': true,
        'shape': {'kind': 'square', 'side': 1},
        'choice': {'b': 'b'},
        'pet': {'bark': true},
        'value': {'v': 'v'},
        'words': <Object?>[],
        'maybe': null,
      },
    );
  });

  group('JSON the schema does not admit fails where it is', () {
    for (final (json, at) in [
      ('{"scalar": 1.5}', r'$.scalar'),
      ('{"scalar": null}', r'$.scalar'),
      ('{"scalar": []}', r'$.scalar'),
      ('{"words": ["a", 1]}', r'$.words[1]'),
      // The member the discriminator names says where, as no other decodes it.
      ('{"shape": {"kind": "circle", "radius": "1"}}', r'$.shape.radius'),
      ('{"shape": {"kind": "triangle"}}', r'$.shape'),
      // Where it names none, the last one tried does.
      ('{"shape": {"kind": "triangle", "radius": "1"}}', r'$.shape.radius'),
      ('{"event": {"type": "opened", "at": "x"}}', r'$.event.at'),
      ('{"event": {"type": "closed", "by": 1}}', r'$.event.by'),
      ('{"event": {"type": "archived"}}', r'$.event'),
      ('{"label": {"name": 1}}', r'$.label.name'),
      ('{"choice": {"a": "x", "b": "y"}}', r'$.choice'),
      ('{"choice": {}}', r'$.choice'),
      ('{"pet": {}}', r'$.pet'),
      ('{"value": {"v": true}}', r'$.value.v'),
      ('{"maybe": {"kind": "circle"}}', r'$.maybe'),
      ('{"target": {"name": "a", "size": "1"}}', r'$.target.size'),
      ('{"counted": {}}', r'$.counted'),
      ('{"counted": {"a": "x", "b": "y"}}', r'$.counted'),
    ]) {
      test(json, () => expect(failure(json), startsWith('$at: ')));
    }

    test('and why, as the one member of its kind says', () {
      expect(failure('{"label": {}}'), r'$.label: missing required key name');
      expect(
        failure('{"label": "other"}'),
        r'$.label: expected one of "bug", "docs", got a string',
      );
      expect(
        failure('{"label": 1}'),
        r'$.label: expected a value of Label, got a number',
      );
      // It is closed: an object with another key is no value of the union.
      expect(
        failure('{"label": {"name": "a", "color": "red"}}'),
        r'$.label: expected a value of Label, got an object',
      );
    });

    test('and why, as the member the discriminator names says', () {
      expect(
        failure('{"shape": {"kind": "circle", "side": "2"}}'),
        r'$.shape: missing required key radius',
      );
    });

    test('and why, as the class of that member whose keys it has says', () {
      // `equals` is a member met with each member of another union.
      expect(
        failure(
          '{"tagged": {"op": "equals", "field": "a", "value": 1, "name": "b"}}',
        ),
        r'$.tagged.value: expected a string, got a number',
      );
      expect(
        failure(
          '{"tagged": {"op": "equals", "field": "a", "value": 1, "id": 1}}',
        ),
        r'$.tagged.value: expected a string, got a number',
      );
    });

    test('however deep it is in members of the union it is of', () {
      // Each level is read once: twice, 40 levels would never end.
      String nested(String leaf) =>
          '{"filter": ${'{"op": "all", "all": [' * 40}$leaf${']}' * 40}}';
      expect(
        failure(nested('{"op": "equals", "field": "a"}')),
        '\$.filter${'.all[0]' * 40}: missing required key value',
      );
      final json = nested('{"op": "equals", "field": "a", "value": "b"}');
      expect(encode(decode(json)), jsonDecode(json));
    });

    test('however deep it is in members that hold the union alike', () {
      // Both members read `terms` first: each level read for each of them,
      // 40 levels would never end.
      String nested(String leaf) =>
          '{"expression": '
          '${'{"terms": [' * 40}$leaf${'], "op": "*"}' * 40}}';
      expect(
        failure(nested('"x"')),
        '\$.expression${'.terms[0]' * 40}: '
        'expected a value of Expression, got a string',
      );
      final json = nested('1');
      expect(encode(decode(json)), jsonDecode(json));
    });

    test('however deep it is in a member the discriminator does not name', () {
      // `Section`, named, reads `children` before the `title` it lacks:
      // `Group`, which has none, read them again at each level.
      final json =
          '{"block": '
          '${'{"type": "Section", "children": [' * 40}${']}' * 40}}';
      expect(encode(decode(json)), jsonDecode(json));
    });
  });
}
