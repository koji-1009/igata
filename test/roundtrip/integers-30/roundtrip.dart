import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// The `Holder` [json] decodes to.
Holder holder(String json) => const GetHolderOperation()
    .decodeResponse(
      IgataRawResponse(
        statusCode: 200,
        body: Uint8List.fromList(utf8.encode(json)),
      ),
    )
    .dataOrThrow;

/// The message of the [IgataResponseBodyException] decoding [json] throws.
String failure(String json) {
  try {
    holder(json);
  } on IgataResponseBodyException catch (e) {
    return e.message;
  }
  fail('$json decoded');
}

void main() {
  test('in 3.0, as OpenAPI 3.0.4 says, an integer is a number whose value '
      'is one, whatever its notation', () {
    expect(holder('{"n": 1}').n, 1);
    expect(holder('{"n": -0}').n, 0);
    expect(holder('{"n": 1.0}').n, 1);
    expect(holder('{"n": 1E2}').n, 100);
    expect(holder('{"n": 1e0}').n, 1);
    for (final n in ['1.5', '9223372036854775808']) {
      expect(failure('{"n": $n}'), r'$.n: expected an integer, got a number');
    }
  });

  test('a number is any', () {
    expect(holder('{"x": 1.0}').x, 1.0);
    expect(holder('{"x": 1E2}').x, 100);
    expect(holder('{"x": 1}').x, 1);
  });

  test('an enum of integers compares the value', () {
    expect(holder('{"level": 2}').level, HolderLevel.$2);
    expect(holder('{"level": 1.0}').level, HolderLevel.$1);
  });

  test("a union's integer variant takes an integer by value", () {
    expect(holder('{"scalar": 1}').scalar, const ScalarInt(1));
    expect(holder('{"scalar": 1.0}').scalar, const ScalarInt(1));
    expect(holder('{"scalar": "1"}').scalar, const ScalarString('1'));
    expect(
      failure('{"scalar": 1.5}'),
      r'$.scalar: expected a value of Scalar, got a number',
    );
  });
}
