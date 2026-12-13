import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

final base = Uri.parse('https://api.example.com/base');

/// A response of status 200 whose body is [json].
RawResponse ok(String json) =>
    RawResponse(statusCode: 200, body: Uint8List.fromList(utf8.encode(json)));

/// The JSON value [request] sends.
Object? sent(RawRequest request) => jsonDecode(utf8.decode(request.body!));

/// The `Nested` [json] decodes to.
Nested nested(String json) =>
    const EchoNestedOperation().decodeResponse(ok(json)).dataOrThrow;

/// Where decoding [json] as a `Nested` fails.
String failure(String json) {
  try {
    nested(json);
  } on ResponseBodyException catch (e) {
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

  test('of two that reach each other, the class holds the typedef', () {
    const json = '[[[]], []]';
    final even = const EchoEvenOperation().decodeResponse(ok(json)).dataOrThrow;
    expect(
      even,
      const Even([
        [Even([])],
        [],
      ]),
    );
    expect(
      sent(EchoEvenOperation(body: even).toRawRequest(base)),
      jsonDecode(json),
    );
  });

  test('parameters and a body are read as an operation sends them', () {
    const operation = SendShapeOperation(
      shape: Even([
        [Even([])],
        [],
      ]),
      xTree: Tree({
        'a': Tree({}),
        'b': Tree({'c': Tree({})}),
      }),
      body: Cons(1, Cons(2, null)),
    );
    final hook = ReceiveShapeWebhook.fromRawRequest(
      operation.toRawRequest(base),
    );
    expect(hook.shape, operation.shape);
    expect(hook.xTree, operation.xTree);
    expect(hook.body, operation.body);
  });
}
