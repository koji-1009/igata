import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// A response of status 200 whose body is [json].
IgataRawResponse ok(String json) => IgataRawResponse(
  statusCode: 200,
  body: Uint8List.fromList(utf8.encode(json)),
);

/// The item [json] decodes to.
Item decode(String json) =>
    const EchoItemOperation().decodeResponse(ok(json)).dataOrThrow;

/// The JSON value [item] encodes to.
Object? encode(Item item) => jsonDecode(
  utf8.decode(EchoItemOperation(body: item).toRawRequest(null).body!),
);

/// The items [json] decodes to.
List<Item> decodeAll(String json) =>
    const EchoItemsOperation().decodeResponse(ok(json)).dataOrThrow;

/// The JSON value [items] encode to.
Object? encodeAll(List<Item> items) => jsonDecode(
  utf8.decode(EchoItemsOperation(body: items).toRawRequest(null).body!),
);

/// Where decoding [json] with [decoder] fails.
String failure(String json, [Object? Function(String) decoder = decode]) {
  try {
    decoder(json);
  } on IgataResponseBodyException catch (e) {
    return e.message.substring(0, e.message.indexOf(': '));
  }
  fail('$json decoded');
}

/// The message of the failure decoding [json].
String message(String json) {
  try {
    decode(json);
  } on IgataResponseBodyException catch (e) {
    return e.message;
  }
  fail('$json decoded');
}

void main() {
  group('JSON the schema admits decodes and encodes to the same JSON', () {
    for (final json in [
      '{"id": 1, "name": null, "object": "item"}',
      '{"id": 2, "name": "two", "object": "item", "note": "n", "tag": null, '
          '"count": 1.5, "ratio": 2.5, "flags": [true, false], "kind": "b", '
          '"attrs": {"x": 1, "y": -2}, "extra": {"k": "v", "n": 3}, '
          '"children": [{"id": 3, "name": "three", "object": "item", '
          '"tag": "t"}]}',
      '{"id": 1.0, "name": "", "object": "item", "count": 0, "ratio": 1, '
          '"flags": [], "attrs": {}, "extra": {}, "children": []}',
      '{"id": 4, "name": null, "object": "item", "required": {"k": "r"}, '
          '"deprecated": true, "print": "p", "experimental": "e"}',
      r'{"id": 5, "name": null, "object": "item", "mark": {"a": 1}, '
          r'"marked": {"m": "say \"hi\""}}',
      '{"id": 6, "name": null, "object": "item", '
          '"address": {"country": "Canada", "postal_code": "K1M 1M4"}}',
      '{"id": 7, "name": null, "object": "item", "fixed": {"pair": [1, 2], '
          '"shape": {"b": [], "a": 1}, "nothing": null, '
          '"list": [1, null, "a"], "some": {"x": [null]}}}',
    ]) {
      test(json, () => expect(encode(decode(json)), jsonDecode(json)));
    }
  });

  test('values are of their Dart types', () {
    final item = decode(
      '{"id": 1.0, "name": "one", "object": "item", "ratio": 2, "kind": "a", '
      '"attrs": {"x": 1}, "extra": {"k": "v", "n": 3}}',
    );
    expect(item.id, 1);
    expect(item.name, 'one');
    expect(item.object, 'item');
    expect(item.note, isNull);
    expect(item.tag, const IgataOmitted<String?>());
    expect(item.count, isNull);
    expect(item.ratio, isA<double>());
    expect(item.ratio, 2);
    expect(item.flags, isNull);
    expect(item.kind, ItemKind.a);
    expect(item.attrs, {'x': 1});
    expect(item.extra?.k, 'v');
    expect(item.extra?.additionalProperties, {'n': 3});
    expect(item.children, isNull);
  });

  group('an optional property that admits null', () {
    test('left out is IgataOmitted, and is left out', () {
      final item = decode('{"id": 1, "name": null, "object": "item"}');
      expect(item.tag, const IgataOmitted<String?>());
      expect(item.tag.valueOrNull, isNull);
      expect(encode(item), isNot(contains('tag')));
    });

    test('null is IgataPresent(null), and is null', () {
      final item = decode(
        '{"id": 1, "name": null, "object": "item", "tag": null}',
      );
      expect(item.tag, const IgataPresent<String?>(null));
      expect(item.tag.valueOrNull, isNull);
      expect(encode(item), containsPair('tag', null));
    });

    test('a value is IgataPresent with it', () {
      final item = decode(
        '{"id": 1, "name": null, "object": "item", "tag": "t"}',
      );
      expect(item.tag, const IgataPresent<String?>('t'));
      expect(item.tag.valueOrNull, 't');
      expect(encode(item), containsPair('tag', 't'));
    });
  });

  group('a value made in Dart encodes as its properties say', () {
    test('an optional property left out is left out, IgataOmitted too', () {
      expect(encode(const Item(id: 1, name: null)), {
        'id': 1,
        'name': null,
        'object': 'item',
      });
    });

    test('IgataPresent(null) is null', () {
      expect(encode(const Item(id: 1, name: 'n', tag: IgataPresent(null))), {
        'id': 1,
        'name': 'n',
        'object': 'item',
        'tag': null,
      });
    });

    test('values', () {
      expect(
        encode(
          const Item(
            id: 1,
            name: 'n',
            note: 'x',
            tag: IgataPresent('t'),
            count: 2,
            ratio: 0.5,
            flags: [true],
            kind: ItemKind.b,
            attrs: {'a': 1},
            children: [Item(id: 2, name: null)],
          ),
        ),
        {
          'id': 1,
          'name': 'n',
          'object': 'item',
          'note': 'x',
          'tag': 't',
          'count': 2,
          'ratio': 0.5,
          'flags': [true],
          'kind': 'b',
          'attrs': {'a': 1},
          'children': [
            {'id': 2, 'name': null, 'object': 'item'},
          ],
        },
      );
    });

    test('and not as additionalProperties says of their keys', () {
      expect(
        encode(
          const Item(
            id: 1,
            name: null,
            extra: Extra(k: 'v', additionalProperties: {'k': 1, 'n': 3}),
            required: Extra(additionalProperties: {'k': 1}),
          ),
        ),
        {
          'id': 1,
          'name': null,
          'object': 'item',
          'extra': {'k': 'v', 'n': 3},
          'required': <String, Object?>{},
        },
      );
    });
  });

  test('copyWith keeps a field left out, and replaces one given', () {
    const item = Item(
      id: 1,
      name: 'one',
      note: 'n',
      tag: IgataPresent(null),
      extra: Extra(k: 'v', additionalProperties: {'n': 3}),
    );
    expect(item.copyWith(), item);
    expect(encode(item.copyWith(id: 2)), {
      'id': 2,
      'name': 'one',
      'object': 'item',
      'note': 'n',
      'tag': null,
      'extra': {'k': 'v', 'n': 3},
    });
    expect(
      encode(item.copyWith(tag: const IgataOmitted())),
      isNot(contains('tag')),
    );
    expect(
      item.extra!.copyWith(additionalProperties: {'m': 4}),
      const Extra(k: 'v', additionalProperties: {'m': 4}),
    );
  });

  test('values decoded from the same JSON are equal', () {
    const json =
        '{"id": 2, "name": "two", "object": "item", "tag": null, '
        '"flags": [true], "attrs": {"x": 1}, "extra": {"n": 3}, '
        '"children": [{"id": 3, "name": null, "object": "item"}], '
        '"paired": {"pair": [["a"], 1]}, "marked": {"m": "say \\"hi\\""}}';
    expect(decode(json), decode(json));
    expect(decode(json).hashCode, decode(json).hashCode);
    expect(decode(json), isNot(decode(json.replaceFirst('"x": 1', '"x": 2'))));
    expect(decode(json), isNot(decode(json.replaceFirst('"tag": null, ', ''))));
    expect(decode(json), isNot(decode(json.replaceFirst('["a"]', '["b"]'))));
  });

  test('a key the schema does not declare is not kept', () {
    expect(
      encode(decode('{"id": 1, "name": null, "object": "item", "other": 1}')),
      {'id': 1, 'name': null, 'object': 'item'},
    );
  });

  group('JSON the schema does not admit fails where it is', () {
    for (final (json, at) in [
      ('[]', r'$'),
      ('{"name": null, "object": "item"}', r'$'),
      ('{"id": 1, "object": "item"}', r'$'),
      ('{"id": 1, "name": null}', r'$'),
      ('{"id": "1", "name": null, "object": "item"}', r'$.id'),
      ('{"id": 1.5, "name": null, "object": "item"}', r'$.id'),
      ('{"id": null, "name": null, "object": "item"}', r'$.id'),
      ('{"id": 1, "name": 2, "object": "item"}', r'$.name'),
      ('{"id": 1, "name": null, "object": "items"}', r'$.object'),
      ('{"id": 1, "name": null, "object": "item", "note": null}', r'$.note'),
      ('{"id": 1, "name": null, "object": "item", "count": "1"}', r'$.count'),
      ('{"id": 1, "name": null, "object": "item", "kind": "c"}', r'$.kind'),
      (
        '{"id": 1, "name": null, "object": "item", "flags": [true, 1]}',
        r'$.flags[1]',
      ),
      (
        '{"id": 1, "name": null, "object": "item", "attrs": {"x": 1, "y": 1.5}}',
        r'$.attrs.y',
      ),
      (
        '{"id": 1, "name": null, "object": "item", "extra": {"k": 1}}',
        r'$.extra.k',
      ),
      (
        '{"id": 1, "name": null, "object": "item", "extra": {"n": "3"}}',
        r'$.extra.n',
      ),
      (
        '{"id": 1, "name": null, "object": "item", "children": '
            '[{"id": 2, "name": null, "object": "item"}, '
            '{"id": 3, "object": "item"}]}',
        r'$.children[1]',
      ),
    ]) {
      test(json, () => expect(failure(json), at));
    }

    for (final (fixed, at) in [
      ('"pair": [1, 3], "shape": {"a": 1, "b": []}, "nothing": null', 'pair'),
      ('"pair": [2, 1], "shape": {"a": 1, "b": []}, "nothing": null', 'pair'),
      ('"pair": [1, 2], "shape": {"a": 1}, "nothing": null', 'shape'),
      ('"pair": [1, 2], "shape": {"a": 1, "b": []}, "nothing": 0', 'nothing'),
      (
        '"pair": [1, 2], "shape": {"a": 1, "b": []}, "nothing": null, '
            '"list": {}',
        'list',
      ),
      (
        '"pair": [1, 2], "shape": {"a": 1, "b": []}, "nothing": null, '
            '"some": null',
        'some',
      ),
    ]) {
      final json =
          '{"id": 1, "name": null, "object": "item", "fixed": {$fixed}}';
      test(json, () => expect(failure(json), '\$.fixed.$at'));
    }
  });

  test('a failure names the values the schema lists as JSON', () {
    expect(
      message('{"id": 1, "name": null, "object": "item", "mark": "hi"}'),
      r'$.mark: expected one of "say \"hi\"", {"a": 1}, got a string',
    );
    expect(
      message(
        '{"id": 1, "name": null, "object": "item", "marked": {"m": "hi"}}',
      ),
      r'$.marked.m: expected "say \"hi\"", got a string',
    );
  });

  test('a key the schema rules out fails, any other it does not declare is '
      'left out', () {
    String item(String shared) =>
        '{"id": 1, "name": null, "object": "item", "shared": $shared}';
    expect(
      message(item('{"url": "u", "secret": "s"}')),
      r'$.shared.secret: expected no value, got a string',
    );
    expect(
      encode(decode(item('{"url": "u", "other": 1}'))),
      containsPair('shared', {'url': 'u'}),
    );
  });

  test('a list of a fixed length fails at the item, or where its length is '
      'another', () {
    String item(String pair) =>
        '{"id": 1, "name": null, "object": "item", "paired": {"pair": $pair}}';
    expect(
      message(item('[["a"], "1"]')),
      r'$.paired.pair[1]: expected an integer, got a string',
    );
    expect(
      message(item('[["a", 2], 1]')),
      r'$.paired.pair[0][1]: expected a string, got a number',
    );
    for (final pair in ['[["a"]]', '[["a"], 1, 2]']) {
      expect(
        message(item(pair)),
        r'$.paired.pair: expected an array of 2 items, got an array',
      );
    }
  });

  group('a list of items', () {
    test('decodes and encodes to the same JSON', () {
      const json =
          '[{"id": 1, "name": null, "object": "item"}, '
          '{"id": 2, "name": "b", "object": "item", "tag": null}]';
      expect(encodeAll(decodeAll(json)), jsonDecode(json));
    });

    test('fails where an item does not decode', () {
      expect(
        failure(
          '[{"id": 1, "name": null, "object": "item"}, '
          '{"id": "2", "name": null, "object": "item"}]',
          decodeAll,
        ),
        r'$[1].id',
      );
      expect(failure('{}', decodeAll), r'$');
    });
  });
}
