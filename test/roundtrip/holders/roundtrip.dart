import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

final base = Uri.parse('https://api.example.com/base');

/// A response of status 200 whose body is [json].
IgataRawResponse ok(String json) => IgataRawResponse(
  statusCode: 200,
  body: Uint8List.fromList(utf8.encode(json)),
);

/// The JSON value [request] sends.
Object? sent(IgataRawRequest request) => jsonDecode(utf8.decode(request.body!));

/// The `Nested` [json] decodes to.
Nested nested(String json) =>
    const EchoNestedOperation().decodeResponse(ok(json)).dataOrThrow;

/// Where decoding [json] as a `Nested` fails.
String failure(String json) {
  try {
    nested(json);
  } on IgataResponseBodyException catch (e) {
    return e.message.substring(0, e.message.indexOf(': '));
  }
  fail('$json decoded');
}

void main() {
  group('a class that holds a value', () {
    test('decodes and encodes JSON as the value it holds', () {
      for (final json in ['[]', '[[], [[]]]', '[[[], []], []]']) {
        expect(
          sent(EchoNestedOperation(body: nested(json)).toRawRequest(base)),
          jsonDecode(json),
        );
      }
    });

    test('holds the value it is made with', () {
      final value = nested('[[], [[]]]');
      expect(
        value,
        const Nested([
          Nested([]),
          Nested([Nested([])]),
        ]),
      );
      expect(value.value[1].value.single.value, isEmpty);
    });

    test('equals another that holds the same value', () {
      final a = nested('[[], [[]]]');
      final b = nested('[[], [[]]]');
      expect(identical(a, b), isFalse);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(nested('[[[]], []]')));
    });

    test('fails to decode where the value it holds does, saying where', () {
      expect(failure('[[], [1]]'), r'$[1][0]');
      expect(failure('{}'), r'$');
    });
  });

  test('a map of itself holds the map', () {
    const json = '{"a": {}, "b": {"c": {}}}';
    final tree = const EchoTreeOperation().decodeResponse(ok(json)).dataOrThrow;
    expect(
      tree,
      const Tree({
        'a': Tree({}),
        'b': Tree({'c': Tree({})}),
      }),
    );
    expect(
      sent(EchoTreeOperation(body: tree).toRawRequest(base)),
      jsonDecode(json),
    );
  });

  group('one that admits null', () {
    test('is null for null', () {
      expect(
        const EchoConsOperation().decodeResponse(ok('null')).dataOrThrow,
        isNull,
      );
    });

    test('holds the rest', () {
      const json = '[1, [2, null]]';
      final cons = const EchoConsOperation()
          .decodeResponse(ok(json))
          .dataOrThrow;
      expect(cons, const Cons(1, Cons(2, null)));
      expect(
        sent(EchoConsOperation(body: cons).toRawRequest(base)),
        jsonDecode(json),
      );
    });
  });

  test('of two that reach each other, each class holds the other', () {
    const json = '[[[]], []]';
    final even = const EchoEvenOperation().decodeResponse(ok(json)).dataOrThrow;
    expect(
      even,
      const Even([
        Odd([Even([])]),
        Odd([]),
      ]),
    );
    expect(
      sent(EchoEvenOperation(body: even).toRawRequest(base)),
      jsonDecode(json),
    );
  });

  test('parameters and a body are sent as the values they hold', () {
    final request = const SendShapeOperation(
      shape: Even([
        Odd([Even([])]),
        Odd([]),
      ]),
      xTree: Tree({
        'a': Tree({}),
        'b': Tree({'c': Tree({})}),
      }),
      body: Cons(1, Cons(2, null)),
    ).toRawRequest(base);
    // Each item of the array, an array itself, is its JSON text.
    expect(request.url.query, 'shape=%5B%5B%5D%5D&shape=%5B%5D');
    // Keys and values, each value an object's JSON text, percent-encoded.
    expect(request.headers['x-tree'], 'a,%7B%7D,b,%7B%22c%22%3A%7B%7D%7D');
    expect(sent(request), [
      1,
      [2, null],
    ]);
  });

  test('a header is read as the value it holds', () {
    final result = const SendShapeOperation().decodeResponse(
      IgataRawResponse(
        statusCode: 204,
        headers: {
          'x-tree': ['a,%7B%7D,b,%7B%22c%22%3A%7B%7D%7D'],
        },
      ),
    ) as SendShapeResult204;
    expect(
      result.xTree,
      const Tree({
        'a': Tree({}),
        'b': Tree({'c': Tree({})}),
      }),
    );
  });
}
