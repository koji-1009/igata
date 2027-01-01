import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// A response of `multipart/<subtype>` (with the boundary `B`, unless
/// [contentType] is given) whose body is [text], its characters its bytes.
IgataRawResponse multipart(
  String text, {
  String subtype = 'form-data',
  String? contentType,
}) => IgataRawResponse(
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

/// Matches an [IgataResponseBodyException] whose message is [message].
Matcher bodyException(String message) => isA<IgataResponseBodyException>()
    .having((e) => e.message, 'message', message);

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
          '${part('pair', 'a')}'
          '${part('pair', '1')}'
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
          note: const IgataPresent('null'),
          pair: const GetFormResponse200Pair('a', 1),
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
        throwsA(bodyException(r'$.count: not valid JSON')),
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
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart(
            '${part('name', 'n')}${part('count', '1')}'
            '${part('count', 'x')}--B--',
          ),
        ),
        throwsA(bodyException(r'$.count[1]: not valid JSON')),
      );
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart('${part('name', 'n')}${part('extra', 'x')}--B--'),
        ),
        throwsA(bodyException(r'$.extra: not valid JSON')),
      );
    });

    test('starts past a preamble, whatever its lines, or a line break', () {
      const operation = GetFieldsOperation();
      for (final preamble in ['A multipart message.\r\n\r\n', '\r\n']) {
        expect(
          operation
              .decodeResponse(multipart('$preamble${part('a', '1')}--B--'))
              .dataOrThrow,
          {'a': '1'},
        );
        expect(
          operation.decodeResponse(multipart('$preamble--B--\r\n')).dataOrThrow,
          isEmpty,
        );
      }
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
      for (final body in [
        '--B',
        '--B\r\n',
        '--B\r\na: b',
        // No empty line ends the part's headers.
        '--B\r\na: b\r\n--B--\r\n',
        'no parts',
      ]) {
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
          'content-disposition: form-data; name="x%22%0D%0Ay"\r\n'
          '\r\n'
          '1\r\n'
          '--a b--\r\n',
          contentType: 'multipart/form-data; Boundary="a b"',
        ),
      );
      expect(result.dataOrThrow, {'x"\r\ny': '1'});
    });

    test('malformed UTF-8 in a name is replaced', () {
      final result = const GetFieldsOperation().decodeResponse(
        multipart('${part('caf\xe9', '1')}--B--'),
      );
      expect(result.dataOrThrow, {'caf\u{fffd}': '1'});
    });

    test('a quoted name of escaped characters is read', () {
      final result = const GetFieldsOperation().decodeResponse(
        multipart(
          '--B\r\n'
          'content-disposition: form-data; name="a\\"b\\\\c"\r\n'
          '\r\n'
          '1\r\n'
          '--B--',
        ),
      );
      expect(result.dataOrThrow, {r'a"b\c': '1'});
    });

    test("a part's text is in its charset", () {
      final result = const GetFormOperation().decodeResponse(
        multipart(
          '${part('name', '\xe9', type: 'text/plain; charset=iso-8859-1')}'
          '${part('tags', 'Zo\xc3\xab', type: 'text/plain; charset="UTF-8"')}'
          '${part('tags', 'Zo\xeb\xff', type: 'text/plain')}'
          '--B--',
        ),
      );
      expect(result.dataOrThrow.name, 'é');
      expect(result.dataOrThrow.tags, ['Zoë', 'Zo\u{fffd}\u{fffd}']);
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart(
            '${part('name', 'a', type: 'text/plain; charset=x-no')}--B--',
          ),
        ),
        throwsA(bodyException(r'$.name: an unknown charset, x-no')),
      );
      expect(
        () => const GetFormOperation().decodeResponse(
          multipart(
            '${part('name', '\xe9', type: 'text/plain; charset=us-ascii')}--B--',
          ),
        ),
        throwsA(bodyException(r'$.name: not us-ascii')),
      );
    });

    test("a part's body is decoded from its content-transfer-encoding", () {
      String encoded(String name, String encoding, String body) =>
          '--B\r\n'
          'content-disposition: form-data; name="$name"\r\n'
          'content-transfer-encoding: $encoding\r\n'
          '\r\n'
          '$body\r\n';
      final result = const GetFormOperation().decodeResponse(
        multipart(
          '${encoded('name', 'Quoted-Printable', 'Zo=C3=\r\n=AB=3d')}'
          '${encoded('file', 'BASE64', 'AP\r\n8=')}'
          '${encoded('kind', '7bit', 'b')}'
          '${encoded('tags', '8bit', '\xc3\xa9')}'
          '--B--',
        ),
      );
      expect(result.dataOrThrow.name, 'Zoë=');
      expect(result.dataOrThrow.file, Uint8List.fromList([0, 255]));
      expect(result.dataOrThrow.kind, GetFormResponse200Kind.b);
      expect(result.dataOrThrow.tags, ['é']);
      for (final (encoding, body, message) in [
        ('base64', 'A', 'a part not in base64'),
        ('quoted-printable', 'a=G1', 'a part not in quoted-printable'),
        ('quoted-printable', 'a=', 'a part not in quoted-printable'),
        (
          'x-uuencode',
          'a',
          'a part of an unknown content-transfer-encoding, '
              'x-uuencode',
        ),
      ]) {
        expect(
          () => const GetFormOperation().decodeResponse(
            multipart('${encoded('name', encoding, body)}--B--'),
          ),
          throwsA(bodyException(message)),
          reason: encoding,
        );
      }
    });

    test('empty is null', () {
      expect(
        () => const GetFormOperation().decodeResponse(multipart('')),
        throwsA(bodyException(r'$: expected an object, got null')),
      );
    });
  });

  group('a field in a style (3.2)', () {
    test('is read from the parts its style writes', () {
      final result = const GetStyledOperation().decodeResponse(
        multipart(
          '${part('tags', 'a,b')}'
          '${part('ids', '1|2')}'
          '${part('words', 'x y')}'
          '${part('files', '\x01')}'
          '${part('files', '\x02')}'
          '${part('filter[name]', 'n')}'
          '${part('filter[tags]', 'a')}'
          '${part('filter[tags]', 'b')}'
          '${part('filter[child][name]', 'c')}'
          '${part('filter[child][tags]', 'd')}'
          '${part('point', 'x,1,y,2')}'
          '${part('w', '3')}'
          '${part('h', '4')}'
          '${part('count', '5')}'
          '${part('mix', '1', type: 'application/json')}'
          '${part('filter[', '6')}'
          '${part('counts', 'a,1,b,2')}'
          '${part('pair', 'a,1')}'
          '--B--',
        ),
      );
      expect(
        result.dataOrThrow,
        GetStyledResponse200(
          tags: const ['a', 'b'],
          ids: const [1, 2],
          words: const ['x', 'y'],
          files: [
            Uint8List.fromList([1]),
            Uint8List.fromList([2]),
          ],
          filter: const Node(
            name: 'n',
            tags: ['a', 'b'],
            child: Node(name: 'c', tags: ['d']),
          ),
          point: const GetStyledResponse200Point(x: 1, y: 2),
          size: const GetStyledResponse200Size(w: 3, h: 4),
          count: 5,
          mix: GetStyledResponse200Mix.$1,
          counts: const {'a': 1, 'b': 2},
          pair: const GetStyledResponse200Pair('a', 1),
        ),
      );
      // Its text is not percent-encoded, as a form's is.
      expect(
        const GetStyledOperation()
            .decodeResponse(multipart('${part('tags', 'a%2Fb,c+d')}--B--'))
            .dataOrThrow,
        const GetStyledResponse200(tags: ['a%2Fb', 'c+d']),
      );
      expect(
        const GetStyledOperation()
            .decodeResponse(multipart('${part('mix', 'a')}--B--'))
            .dataOrThrow,
        const GetStyledResponse200(mix: GetStyledResponse200Mix.a),
      );
    });

    test('a key of both a value and keys is an exception', () {
      for (final parts in [
        [part('filter[child]', '1'), part('filter[child][name]', 'c')],
        [part('filter[child][name]', 'c'), part('filter[child]', '1')],
      ]) {
        expect(
          () => const GetStyledOperation().decodeResponse(
            multipart('${parts.join()}--B--'),
          ),
          throwsA(bodyException(r'$.filter: child has both a value and keys')),
        );
      }
      expect(
        () => const GetStyledOperation().decodeResponse(
          multipart(
            '${part('filter[child][name][x]', 'c')}'
            '${part('filter[child][name]', '1')}--B--',
          ),
        ),
        throwsA(bodyException(r'$.filter: name has both a value and keys')),
      );
    });

    test('keys under a value that is not an object are an object, which '
        'its type does not admit', () {
      expect(
        () => const GetStyledOperation().decodeResponse(
          multipart('${part('filter[name][x]', 'v')}--B--'),
        ),
        throwsA(
          bodyException(r'$.filter.name: expected a string, got an object'),
        ),
      );
    });

    test('of an item not what it is read as is an exception', () {
      expect(
        () => const GetStyledOperation().decodeResponse(
          multipart('${part('ids', '1|x')}--B--'),
        ),
        throwsA(bodyException(r'$.ids[1]: not valid JSON')),
      );
      expect(
        () => const GetStyledOperation().decodeResponse(
          multipart('${part('point', 'x,a')}--B--'),
        ),
        throwsA(bodyException(r'$.point.x: not valid JSON')),
      );
      expect(
        () => const GetStyledOperation().decodeResponse(
          multipart('${part('w', 'a')}--B--'),
        ),
        throwsA(bodyException(r'$.size.w: not valid JSON')),
      );
      expect(
        () => const GetStyledOperation().decodeResponse(
          multipart(
            '${part('tags', 'a', type: 'text/plain; charset=x-no')}--B--',
          ),
        ),
        throwsA(bodyException(r'$.tags: an unknown charset, x-no')),
      );
      expect(
        () => const GetRecursiveOperation().decodeResponse(
          multipart('${part('tree[a][b]', 'x')}--B--'),
        ),
        throwsA(bodyException(r'$.tree.a.b: not valid JSON')),
      );
    });
  });

  group('an application/x-www-form-urlencoded response', () {
    IgataRawResponse form(String text) => IgataRawResponse(
      statusCode: 200,
      headers: {
        'content-type': ['application/x-www-form-urlencoded'],
      },
      body: utf8.encode(text),
    );

    test('is its fields by their types, an object its JSON, or in the style '
        'its encoding states', () {
      final result = const GetUrlencodedOperation().decodeResponse(
        form(
          'name=Zo%C3%AB+%26&flag&n=1&tags=a&tags=b&ids=1%7C2'
          '&words=x+y%20z&point=%7B%22x%22%3A3%2C+%22y%22%3A4%7D'
          '&corners=%7B%22x%22%3A1%7D&corners=%7B%22y%22%3A2%7D'
          '&dx=7&dy=8&size=w,5,h,a%2Cb'
          '&filter%5Bname%5D=f&filter[child][tags]=c&extra=6&&',
        ),
      );
      expect(
        result.dataOrThrow,
        const GetUrlencodedResponse200(
          name: 'Zoë &',
          flag: '',
          n: 1,
          tags: ['a', 'b'],
          ids: [1, 2],
          words: ['x', 'y', 'z'],
          point: GetUrlencodedResponse200Point(x: 3, y: 4),
          corners: [
            GetUrlencodedResponse200CornersItem(x: 1),
            GetUrlencodedResponse200CornersItem(y: 2),
          ],
          offset: GetUrlencodedResponse200Offset(dx: 7, dy: 8),
          size: GetUrlencodedResponse200Size(w: 5, h: 'a,b'),
          filter: Node(
            name: 'f',
            child: Node(tags: ['c']),
          ),
          additionalProperties: {'extra': 6},
        ),
      );
    });

    test('has a value up to the next &, a delimiter in any case, and '
        'malformed UTF-8 replaced', () {
      expect(
        const GetUrlencodedOperation()
            .decodeResponse(form('name=a=b&ids=1%7c2&flag=caf%E9'))
            .dataOrThrow,
        const GetUrlencodedResponse200(
          name: 'a=b',
          ids: [1, 2],
          flag: 'caf\u{fffd}',
        ),
      );
      expect(
        const GetUrlencodedOperation()
            .decodeResponse(
              IgataRawResponse(
                statusCode: 200,
                headers: const {
                  'content-type': ['application/x-www-form-urlencoded'],
                },
                body: latin1.encode('name=caf\xe9'),
              ),
            )
            .dataOrThrow,
        const GetUrlencodedResponse200(name: 'caf\u{fffd}'),
      );
    });

    test('has an object under its name', () {
      expect(
        const GetOwnedOperation()
            .decodeResponse(form('owner=%7B%22name%22%3A%22a%22%7D'))
            .dataOrThrow,
        const GetOwnedResponse200(owner: Node(name: 'a')),
      );
    });

    test('empty is no fields', () {
      expect(
        const GetUrlencodedOperation().decodeResponse(form('')).dataOrThrow,
        const GetUrlencodedResponse200(),
      );
    });

    test('a malformed percent-encoding, or a value not what it is read as, '
        'is an exception', () {
      expect(
        () => const GetUrlencodedOperation().decodeResponse(form('name=%G1')),
        throwsA(bodyException('a form body with a malformed percent-encoding')),
      );
      expect(
        () => const GetUrlencodedOperation().decodeResponse(form('n=a')),
        throwsA(bodyException(r'$.n: not valid JSON')),
      );
      expect(
        () => const GetUrlencodedOperation().decodeResponse(form('point=x,3')),
        throwsA(bodyException(r'$.point: not valid JSON')),
      );
      expect(
        () => const GetUrlencodedOperation().decodeResponse(
          form('corners=%7B%7D&corners=x'),
        ),
        throwsA(bodyException(r'$.corners[1]: not valid JSON')),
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
        '${part('l', '1')}'
        '${part('l', '2')}'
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
      'l': ['1', '2'],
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

  test("a union's objects, arrays and classes are read as either member "
      'reads them', () {
    final a = const GetShapesOperation().decodeResponse(
      multipart(
        '${part('kind', 'a')}'
        '${part('p', '{"name":"n","child":{"name":"c"}}', type: 'application/json')}'
        '${part('s', '{"name":"s"}', type: 'application/json')}'
        '${part('t', '{"x":1}', type: 'application/json')}'
        '${part('q', 'x')}'
        '${part('r', 'x')}'
        '${part('r', '1', type: 'application/json')}'
        '${part('u', '{"v":2}', type: 'application/json')}'
        '--B--',
      ),
    );
    expect(
      a.dataOrThrow,
      const GetShapesResponse200Object1(
        p: Node(
          name: 'n',
          child: Node(name: 'c'),
        ),
        s: Node(name: 's'),
        t: {'x': 1},
        q: ['x'],
        r: GetShapesResponse200Object1R('x', 1),
        u: Leaf(v: 2),
      ),
    );
    final b = const GetShapesOperation().decodeResponse(
      multipart(
        '${part('kind', 'b')}'
        '${part('p', '{"v":1}', type: 'application/json')}'
        '${part('q', '1', type: 'application/json')}'
        '${part('r', '2', type: 'application/json')}'
        '${part('u', 'w')}'
        '--B--',
      ),
    );
    expect(
      b.dataOrThrow,
      const GetShapesResponse200Object2(
        p: Leaf(v: 1),
        q: [1],
        r: GetShapesResponse200Object2R(2),
        u: 'w',
      ),
    );
  });

  group('a multipart response that is an array (3.2)', () {
    test('is its items by position, each read by its type, whatever its '
        'media type', () {
      for (final (json, bytes) in [
        ('application/json', 'application/octet-stream'),
        (null, null),
      ]) {
        final result = const GetTupleOperation().decodeResponse(
          multipart(
            '${part(null, '{"a":1}', type: json)}'
            '${part(null, '\x01', type: bytes)}'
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
      }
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

    test('of arrays, each its JSON', () {
      final result = const GetNestedOperation().decodeResponse(
        multipart('${part(null, '[1,2]')}--B--', subtype: 'mixed'),
      );
      expect(result.dataOrThrow, [
        [1, 2],
      ]);
    });

    test('of multipart/form-data, by position', () {
      final result = const GetPositionsOperation().decodeResponse(
        multipart('${part(null, 'a')}${part('x', 'b')}--B--'),
      );
      expect(result.dataOrThrow, ['a', 'b']);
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

  test('fields whose types reach themselves are read as any other', () {
    final result = const GetRecursiveOperation().decodeResponse(
      multipart(
        '${part('value', '{"a":[1]}', type: 'application/json')}'
        '${part('rows', '[[]]')}'
        '${part('tree[a][b]', '{}')}'
        '${part('group[x][name]', 'n')}'
        '--B--',
      ),
    );
    expect(
      result.dataOrThrow,
      const GetRecursiveResponse200(
        value: JsonMap({
          'a': JsonList([JsonNum(1)]),
        }),
        rows: Rows([
          Rows([Rows([])]),
        ]),
        tree: Tree({
          'a': Tree({'b': Tree({})}),
        }),
        group: GroupMap({'x': GroupObject1(name: 'n')}),
      ),
    );
  });

  test('what may be null is read as the rest of its type', () {
    expect(
      const GetNullableOperation()
          .decodeResponse(
            multipart(
              '${part('tags', 'a')}'
              '${part('pages', '\x01')}'
              '${part('file', '\x02', type: 'text/plain')}'
              '${part('point', 'x,1,y,2')}'
              '--B--',
            ),
          )
          .dataOrThrow,
      GetNullableResponse200(
        tags: const IgataPresent(['a']),
        pages: IgataPresent([
          Uint8List.fromList([1]),
        ]),
        file: IgataPresent(Uint8List.fromList([2])),
        point: const IgataPresent(GetNullableResponse200Point(x: 1, y: 2)),
      ),
    );
    final list = multipart('${part(null, '1')}--B--', subtype: 'mixed');
    expect(const GetNullableListOperation().decodeResponse(list).dataOrThrow, [
      1,
    ]);
    final form = IgataRawResponse(
      statusCode: 200,
      headers: const {
        'content-type': ['application/x-www-form-urlencoded'],
      },
      body: utf8.encode('n=1'),
    );
    expect(
      const GetNullableFormOperation().decodeResponse(form).dataOrThrow,
      const GetNullableFormResponse200(n: 1),
    );
  });

  test('an item that is a file or another value is its bytes, or the '
      'value', () {
    final result = const GetFilesOrNotesOperation().decodeResponse(
      multipart(
        '${part(null, '\x01', type: 'image/png')}'
        '${part(null, '{"v":1}', type: 'application/json')}'
        '--B--',
        subtype: 'mixed',
      ),
    );
    expect(result.dataOrThrow, [
      GetFilesOrNotesResponse200ItemBytes(Uint8List.fromList([1])),
      const Leaf(v: 1),
    ]);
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
