import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// A response of `multipart/<subtype>` (with the boundary `B`, unless
/// [contentType] is given) whose body is [text], its characters its bytes.
RawResponse multipart(
  String text, {
  String subtype = 'form-data',
  String? contentType,
}) => RawResponse(
  statusCode: 200,
  headers: {
    'content-type': [contentType ?? 'multipart/$subtype; boundary=B'],
  },
  body: latin1.encode(text),
);

/// A part named [name] (by position where it is `null`), of [type] where
/// it is given, whose body is [body].
String part(String? name, String body, {String? type}) => [
  '--B\r\n',
  if (name != null) 'content-disposition: form-data; name="$name"\r\n',
  if (type != null) 'content-type: $type\r\n',
  '\r\n',
  body,
  '\r\n',
].join();

/// Matches a [ResponseBodyException] whose message is [message].
Matcher bodyException(String message) =>
    isA<ResponseBodyException>().having((e) => e.message, 'message', message);

void main() {
  group('a multipart/form-data response', () {
    test('is its fields by name, each read by its type', () {
      final result = const GetFormOperation().decodeResponse(
        multipart(
          'preamble\r\n'
          // UTF-8.
          '${part('name', 'Zo\xc3\xab')}'
          '${part('count', '2')}'
          '${part('active', 'true')}'
          '${part('meta', '{"a":1}', type: 'application/json')}'
          '--B\r\n'
          'Content-Disposition: form-data; name="file"; filename="a.bin"\r\n'
          'Content-Type: application/octet-stream\r\n'
          'Content-Transfer-Encoding: binary\r\n'
          '\r\n'
          '\x00\xff\r\n'
          '${part('pages', '\x01')}'
          '${part('pages', '\x02')}'
          '${part('tags', 'a')}'
          '${part('kind', 'b')}'
          '${part('id', '7', type: 'application/json')}'
          '${part('note', 'null')}'
          '${part('extra', '3')}'
          '--B--\r\n'
          'epilogue',
        ),
      );
      expect(
        result.dataOrThrow,
        GetFormResponse200(
          name: 'Zoë',
          count: 2,
          active: true,
          meta: const GetFormResponse200Meta(a: 1),
          file: Uint8List.fromList([0, 255]),
          pages: [
            Uint8List.fromList([1]),
            Uint8List.fromList([2]),
          ],
          tags: const ['a'],
          kind: GetFormResponse200Kind.b,
          id: const StringOrIntInt(7),
          note: const Present('null'),
          additionalProperties: const {'extra': 3},
        ),
      );
    });

    test('a value that may be a string is text where its part is', () {
      final result = const GetFormOperation().decodeResponse(
        multipart(
          '${part('name', 'n')}'
          '${part('id', '7', type: 'text/plain')}'
          '--B--',
        ),
      );
      expect(result.dataOrThrow.id, const StringOrIntString('7'));
    });

    test('a part of no name, or not JSON where JSON is read, is an '
        'exception', () {
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart('${part(null, 'n')}--B--'),
        ),
        throwsA(bodyException('a part without a name')),
      );
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart('${part('name', 'n')}${part('count', 'two')}--B--'),
        ),
        throwsA(bodyException(r'$.count[0]: not valid JSON')),
      );
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart(
            '${part('name', 'n')}${part('count', '1')}'
            '${part('count', '2')}--B--',
          ),
        ),
        throwsA(bodyException(r'$.count: expected an integer, got an array')),
      );
    });

    test('without a boundary, or its closing delimiter, is an exception', () {
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart(part('name', 'n'), contentType: 'multipart/form-data'),
        ),
        throwsA(bodyException('a multipart body without a boundary')),
      );
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart(part('name', 'n')),
        ),
        throwsA(
          bodyException('a multipart body without its closing delimiter'),
        ),
      );
      for (final body in ['--B', '--B\r\n', '--B\r\na: b', 'no parts']) {
        expect(
          () => const GetFormOperation().decodeResponse(multipart(body)),
          throwsA(
            bodyException('a multipart body without its closing delimiter'),
          ),
          reason: body,
        );
      }
    });

    test('a quoted boundary and an escaped name are read', () {
      final result = const GetFieldsOperation().decodeResponse(
        multipart(
          '--a b\r\n'
          'content-disposition: form-data; name="x%22y"\r\n'
          '\r\n'
          '1\r\n'
          '--a b--\r\n',
          contentType: 'multipart/form-data; boundary="a b"',
        ),
      );
      expect(result.dataOrThrow, {'x"y': '1'});
    });

    test('empty is null', () {
      expect(
        () => const GetFormOperation().decodeResponse(multipart('')),
        throwsA(bodyException(r'$: expected an object, got null')),
      );
    });
  });

  test('without a schema, a part is read by its media type', () {
    final result = const GetFieldsOperation().decodeResponse(
      multipart(
        '${part('j', '{"a":1}', type: 'application/vnd.a+json')}'
        '${part('t', 'x', type: 'text/plain; charset=utf-8')}'
        '${part('x', '<a/>', type: 'application/xml')}'
        '${part('s', '<svg/>', type: 'image/svg+xml')}'
        '${part('n', 'y')}'
        '${part('b', '\x01', type: 'image/png')}'
        '--B--',
      ),
    );
    expect(result.dataOrThrow, {
      'j': {'a': 1},
      't': 'x',
      'x': '<a/>',
      's': '<svg/>',
      'n': 'y',
      'b': Uint8List.fromList([1]),
    });
  });

  test('a union is read as its members read each field', () {
    final result = const GetUnionOperation().decodeResponse(
      multipart(
        '${part('b', '1')}${part('x', '2', type: 'application/json')}'
        '${part('l', '3', type: 'application/json')}--B--',
      ),
    );
    expect(
      result.dataOrThrow,
      const GetUnionResponse200Object2(b: 1, x: 2, l: [3]),
    );
    final other = const GetUnionOperation().decodeResponse(
      multipart('${part('a', 'z')}${part('x', 'y')}--B--'),
    );
    expect(other.dataOrThrow, const GetUnionResponse200Object1(a: 'z', x: 'y'));
  });

  group('a multipart response that is an array (3.2)', () {
    test('is its items by position, each read by its type', () {
      final result = const GetTupleOperation().decodeResponse(
        multipart(
          '${part(null, '{"a":1}', type: 'application/json')}'
          '${part(null, '\x01', type: 'application/octet-stream')}'
          '${part(null, '{"a":1}')}'
          '--B--',
          subtype: 'mixed',
        ),
      );
      expect(
        result.dataOrThrow,
        GetTupleResponse200(
          const GetTupleResponse200Item1(a: 1),
          Uint8List.fromList([1]),
          '{"a":1}',
        ),
      );
    });

    test('of one type', () {
      final result = const GetListOperation().decodeResponse(
        multipart(
          '${part(null, '1')}${part(null, '2')}--B--',
          subtype: 'mixed',
        ),
      );
      expect(result.dataOrThrow, [1, 2]);
      expect(
        () => const GetListOperation().decodeResponse(
          multipart(
            '${part(null, '1')}${part(null, 'x')}--B--',
            subtype: 'mixed',
          ),
        ),
        throwsA(bodyException(r'$[1]: not valid JSON')),
      );
    });

    test('empty is null', () {
      expect(
        () => const GetListOperation().decodeResponse(
          multipart('', subtype: 'mixed'),
        ),
        throwsA(bodyException(r'$: expected an array, got null')),
      );
    });
  });

  test('a schema of any value is its fields by name, or null', () {
    final result = const GetAnyOperation().decodeResponse(
      multipart('${part('a', '1')}--B--', subtype: 'mixed'),
    );
    expect(result.dataOrThrow, {'a': '1'});
    expect(
      const GetAnyOperation()
          .decodeResponse(multipart('', subtype: 'mixed'))
          .dataOrNull,
      isNull,
    );
  });
}
