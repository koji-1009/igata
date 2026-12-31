import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

final base = Uri.parse('https://api.example.com/base');

const color = Color(r: 100, g: 200, b: 150);

/// The body of [request] as UTF-8 text.
String text(IgataRawRequest request) => utf8.decode(request.body!);

/// The bytes the body stream of [request] gives.
Future<List<int>> streamed(IgataRawRequest request) async => [
  for (final chunk in await request.bodyStream!.toList()) ...chunk,
];

/// The parts of a multipart [request], each as its headers (by lower-case
/// name) and its bytes as text; of [body], where given, in place of the
/// request's bytes.
List<List<Object>> parts(IgataRawRequest request, [List<int>? body]) {
  final contentType = request.headers['content-type']!;
  const prefix = 'multipart/form-data; boundary=';
  expect(contentType, startsWith(prefix));
  final boundary = contentType.substring(prefix.length);
  final chunks = utf8.decode(body ?? request.body!).split('--$boundary');
  expect(chunks.first, '');
  expect(chunks.last, '--\r\n');
  return [
    for (final chunk in chunks.sublist(1, chunks.length - 1))
      [
        {
          for (final line
              in chunk.substring(2, chunk.indexOf('\r\n\r\n')).split('\r\n'))
            line.substring(0, line.indexOf(': ')).toLowerCase(): line.substring(
              line.indexOf(': ') + 2,
            ),
        },
        chunk.substring(chunk.indexOf('\r\n\r\n') + 4, chunk.length - 2),
      ],
  ];
}

void main() {
  group('the path', () {
    test('its text is percent-encoded where a path cannot hold it', () {
      const editions = GetOldEditionsOperation(isbn: '978');
      expect(
        editions.toRawRequest(base).url.toString(),
        'https://api.example.com/base/b%C3%BCcher/978/alte%20ausgaben',
      );
      expect(
        '$editions',
        'GetOldEditionsOperation(GET /b%C3%BCcher/978/alte%20ausgaben)',
      );
    });

    test('a trailing / is kept', () {
      const root = GetRootOperation();
      expect(
        root.toRawRequest(base).url.toString(),
        'https://api.example.com/base/',
      );
      expect(root.toRawRequest(null).url.toString(), '/');
      expect('$root', 'GetRootOperation(GET /)');
      const folder = GetFolderOperation(name: 'a');
      expect(folder.pathSegments, ['folders', 'a', '']);
      expect(
        folder.toRawRequest(base).url.toString(),
        'https://api.example.com/base/folders/a/',
      );
    });
  });

  group('path parameters', () {
    test('a value is percent-encoded', () {
      expect(
        const GetFileOperation(name: 'a/b c?#%é')
            .toRawRequest(base)
            .url
            .toString(),
        'https://api.example.com/base/files/a%2Fb%20c%3F%23%25%C3%A9',
      );
      expect(
        const GetFileOperation(name: ":@!\$&'()*+,;=")
            .toRawRequest(null)
            .url
            .toString(),
        '/files/%3A%40%21%24%26%27%28%29%2A%2B%2C%3B%3D',
      );
    });

    test('each style', () {
      expect(
        const PathStylesOperation(
          simple: ['blue', 'black', 'brown'],
          simpleExploded: color,
          label: ['blue', 'black', 'brown'],
          labelExploded: color,
          matrix: color,
          matrixExploded: ['blue', 'black', 'brown'],
        ).toRawRequest(null).url.toString(),
        '/styles/blue,black,brown/R=100,G=200,B=150/.blue,black,brown/'
        '.R=100.G=200.B=150/;matrix=R,100,G,200,B,150/'
        ';matrixExploded=blue;matrixExploded=black;matrixExploded=brown',
      );
      expect(
        const MoreStylesOperation(
          label: 'blue',
          matrix: 5,
          matrixArray: ['blue', 'black'],
          matrixObject: color,
        ).toRawRequest(null).url.toString(),
        '/more-styles/.blue/;matrix=5/;matrixArray=blue,black/'
        ';R=100;G=200;B=150',
      );
    });

    test('one that would change the path is not sent', () async {
      final client = ApiClient(
        baseUrl: base,
        fetch: (request) async => fail('sent $request'),
      );
      for (final name in ['', '.', '..']) {
        await expectLater(
          client.getFile(name: name),
          throwsA(
            isA<IgataPathParameterError>()
                .having((e) => e.parameter, 'parameter', 'name')
                .having(
                  (e) => e.message,
                  'message',
                  'path parameter name would change the path',
                ),
          ),
        );
      }
      expect(
        const GetFileOperation(name: '...').toRawRequest(null).url.toString(),
        '/files/...',
      );
      // The segment is checked whole, not each value in it; an array or
      // object with no item or field is undefined, which expands to nothing.
      for (final (id, format, tags, filter, parameter) in [
        ('', '', ['a'], const Filter(name: 'n'), 'id'),
        ('a', 'b', <String>[], const Filter(name: 'n'), 'my tag'),
        ('a', 'b', ['a'], const Filter(), 'filter'),
      ]) {
        expect(
          () => GetReportOperation(
            filter: filter,
            id: id,
            format: format,
            myTag: tags,
          ).toRawRequest(null),
          throwsA(
            isA<IgataPathParameterError>().having(
              (e) => e.parameter,
              'parameter',
              parameter,
            ),
          ),
        );
      }
    });

    test('null and empty values are sent as RFC 6570 expands them', () {
      // null is undefined: nothing, as an empty value is in this style; a
      // matrix name is percent-encoded, and an empty value has no `=`.
      expect(
        const GetReportOperation(
          filter: Filter(name: 'n'),
          id: null,
          format: 'json',
          myTag: ['a', ''],
        ).toRawRequest(null).url.toString(),
        '/reports/.json/;my%20tag=a;my%20tag/name,n',
      );
      expect(
        const GetReportOperation(
          filter: Filter(name: 'n'),
          id: '7',
          format: '',
          myTag: ['b'],
        ).toRawRequest(null).url.toString(),
        '/reports/7./;my%20tag=b/name,n',
      );
    });

    test('a null item or field is left out, and an array or object of no '
        'other is undefined', () {
      ExpandPathOperation expand({
        Map<String, String?> matrix = const {'a': '1', 'b': null, 'c': '2'},
        List<String?> matrixArray = const ['x', null],
      }) => ExpandPathOperation(
        simple: const {'a': '1', 'b': null, 'c': '2'},
        label: const {'a': '1', 'b': null, 'c': '2'},
        labelExploded: const ['x', null, 'y'],
        matrix: matrix,
        matrixArray: matrixArray,
      );
      expect(
        expand().toRawRequest(null).url.toString(),
        '/expand/a,1,c,2/.a,1,c,2/.x.y/;matrix=a,1,c,2/;matrixArray=x',
      );
      for (final (operation, parameter) in [
        (expand(matrix: {}), 'matrix'),
        (expand(matrix: {'a': null}), 'matrix'),
        (expand(matrixArray: []), 'matrixArray'),
        (expand(matrixArray: [null]), 'matrixArray'),
      ]) {
        expect(
          () => operation.toRawRequest(null),
          throwsA(
            isA<IgataPathParameterError>().having(
              (e) => e.parameter,
              'parameter',
              parameter,
            ),
          ),
        );
      }
    });
  });

  group('query parameters', () {
    test('each style, in order', () {
      const search = SearchOperation(
        // RFC 6570 encodes every character but the unreserved ones.
        q: "a b&c(!*')~",
        tags: ['x', 'y'],
        ids: [1, 2, 3],
        spaced: ['a', 'b'],
        piped: ['a', 'b'],
        color: color,
        point: Point(x: 1, y: 2),
        flat: Point(x: 3, y: 4),
        // A percent-encoded triple passes as it is; a lone % is encoded, and
        // so are `#`, `[` and `]`, which a query may not hold, and `&`, `=`
        // and `+`, which a form reads.
        path: '/a/b?c+d%2F%zz#[e]&f=g',
        exact: true,
      );
      const query =
          'q=a%20b%26c%28%21%2A%27%29~&tags=x&tags=y&ids=1,2,3&spaced=a%20b&piped=a%7Cb'
          '&color%5BR%5D=100&color%5BG%5D=200&color%5BB%5D=150&x=1&y=2'
          '&flat=x,3,y,4&path=/a/b?c%2Bd%2F%25zz%23%5Be%5D%26f%3Dg&exact=true';
      expect(
        search.toRawRequest(base).url.toString(),
        'https://api.example.com/base/search?$query',
      );
      expect('$search', 'SearchOperation(GET /search?$query)');
      expect(search.queryParametersAll, {
        'q': ["a b&c(!*')~"],
        'tags': ['x', 'y'],
        'ids': ['1,2,3'],
        'spaced': ['a b'],
        'piped': ['a|b'],
        'color[R]': ['100'],
        'color[G]': ['200'],
        'color[B]': ['150'],
        'x': ['1'],
        'y': ['2'],
        'flat': ['x,3,y,4'],
        'path': ['/a/b?c+d/%zz#[e]&f=g'],
        'exact': ['true'],
      });
    });

    test('deepObject nests an object and repeats an array', () {
      const search = SearchOperation(
        q: 'x',
        filter: Filter(
          name: 'n',
          owner: FilterOwner(name: 'o'),
          tags: ['a', 'b'],
        ),
      );
      const query =
          'q=x&filter%5Bname%5D=n&filter%5Bowner%5D%5Bname%5D=o'
          '&filter%5Btags%5D=a&filter%5Btags%5D=b';
      expect(search.toRawRequest(null).url.toString(), '/search?$query');
      expect(search.queryParametersAll, {
        'q': ['x'],
        'filter[name]': ['n'],
        'filter[owner][name]': ['o'],
        'filter[tags]': ['a', 'b'],
      });
    });

    test('an object in an array is its JSON', () {
      const search = SearchOperation(q: 'x', points: [Point(x: 1, y: 2)]);
      expect(
        search.toRawRequest(null).url.toString(),
        '/search?q=x&points=%7B%22x%22%3A1%2C%22y%22%3A2%7D',
      );
      expect(search.queryParametersAll, {
        'q': ['x'],
        'points': ['{"x":1,"y":2}'],
      });
    });

    test('one left out, or an empty array or object, is not sent', () {
      const search = SearchOperation(
        q: '',
        tags: [],
        ids: [],
        filter: Filter(),
        within: Filter(),
      );
      expect(search.toRawRequest(null).url.toString(), '/search?q=');
      expect('$search', 'SearchOperation(GET /search?q=)');
      expect(search.queryParametersAll, {
        'q': [''],
      });
    });
  });

  group('a query in the path', () {
    test('is sent as written', () {
      const download = DownloadFileOperation(name: 'a b');
      expect(
        download.toRawRequest(base).url.toString(),
        'https://api.example.com/base/files/a%20b?download=1&as=raw',
      );
      expect(
        '$download',
        'DownloadFileOperation(GET /files/a%20b?download=1&as=raw)',
      );
      expect(download.queryParametersAll, {
        'download': ['1'],
        'as': ['raw'],
      });
    });

    test('comes before the parameters', () {
      const search = SearchBetaOperation(q: 'x');
      expect(
        search.toRawRequest(base).url.toString(),
        'https://api.example.com/base/search?beta=true&q=x',
      );
      expect('$search', 'SearchBetaOperation(GET /search?beta=true&q=x)');
      expect(search.queryParametersAll, {
        'beta': ['true'],
        'q': ['x'],
      });
    });

    test('ends at the # of a fragment, which is not sent', () {
      const share = ShareFileOperation(name: 'a');
      expect(
        share.toRawRequest(base).url.toString(),
        'https://api.example.com/base/files/a?as=raw',
      );
      expect('$share', 'ShareFileOperation(PUT /files/a?as=raw)');
    });

    test('goes on past the # and ? of a parameter\'s name', () {
      expect(
        const PutMarkOperation(
          id: 'a',
          at: 'b',
        ).toRawRequest(base).url.toString(),
        'https://api.example.com/base/marks/a/b',
      );
    });
  });

  group('the base URL', () {
    test('keeps its path and query', () async {
      final sent = <IgataRawRequest>[];
      final client = ApiClient(
        baseUrl: Uri.parse('https://api.example.com/base/?key=k'),
        fetch: (request) async {
          sent.add(request);
          return IgataRawResponse(statusCode: 204);
        },
      );
      await client.search(q: 'x');
      expect(
        sent.single.url.toString(),
        'https://api.example.com/base/search?key=k&q=x',
      );
      expect(sent.single.method, 'GET');
    });

    test('of an empty query adds none', () {
      expect(
        const SearchOperation(q: 'x')
            .toRawRequest(Uri.parse('https://api.example.com/base?'))
            .url
            .toString(),
        'https://api.example.com/base/search?q=x',
      );
    });

    test('without a scheme gives a relative URL', () {
      const search = SearchOperation(q: 'x');
      expect(
        search.toRawRequest(Uri.parse('/v2')).url.toString(),
        '/v2/search?q=x',
      );
      expect(
        search.toRawRequest(Uri.parse('//api.example.com/v2')).url.toString(),
        '//api.example.com/v2/search?q=x',
      );
    });
  });

  group('an operation with servers of its own', () {
    test('is sent to its server, whatever the base URL', () async {
      final sent = <IgataRawRequest>[];
      Future<IgataRawResponse> fetch(IgataRawRequest request) async {
        sent.add(request);
        return IgataRawResponse(statusCode: 204);
      }

      final eu = GetAssetServers.server1(region: 'eu');
      await ApiClient(
        baseUrl: base,
        fetch: fetch,
      ).getAsset(server: eu, id: 'a b');
      await ApiClient(fetch: fetch).getAsset(server: eu, id: '1');
      expect(
        [for (final request in sent) request.url.toString()],
        [
          'https://eu.assets.example.com/v2/assets/a%20b',
          'https://eu.assets.example.com/v2/assets/1',
        ],
      );
      expect(
        GetAssetOperation(
          server: Uri.parse('/mock'),
          id: '1',
        ).toRawRequest(base).url.toString(),
        '/mock/assets/1',
      );
    });

    test("its servers' functions put in the variables", () {
      expect(
        GetAssetServers.server1(),
        Uri.parse('https://us.assets.example.com/v2'),
      );
      expect(
        () => GetAssetServers.server1(region: 'ap'),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'region')),
      );
      expect(
        GetAssetServers.server2(host: 'ghe.example.com'),
        Uri.parse('https://ghe.example.com/v2'),
      );
      expect(
        GetAssetServers.server2(host: 'localhost:8080', basePath: 'api/v3'),
        Uri.parse('https://localhost:8080/api/v3'),
      );
    });

    test('its server is part of its value', () {
      final us = GetAssetOperation(server: GetAssetServers.server1(), id: '1');
      final eu = GetAssetOperation(
        server: GetAssetServers.server1(region: 'eu'),
        id: '1',
      );
      expect(
        us,
        GetAssetOperation(
          server: Uri.parse('https://us.assets.example.com/v2'),
          id: '1',
        ),
      );
      expect(
        us.hashCode,
        GetAssetOperation(server: GetAssetServers.server1(), id: '1').hashCode,
      );
      expect(us, isNot(eu));
    });
  });

  test('a wrapper changes the request with copyWith', () async {
    final sent = <IgataRawRequest>[];
    IgataHttpFetch withToken(IgataHttpFetch fetch) =>
        (request) => fetch(
          request.copyWith(
            headers: {...request.headers, 'authorization': 'Bearer t'},
          ),
        );
    final client = ApiClient(
      baseUrl: base,
      fetch: withToken((request) async {
        sent.add(request);
        return IgataRawResponse(statusCode: 204);
      }),
    );
    await client.putNote(body: 'n');
    final request = sent.single;
    expect(request.method, 'PUT');
    expect(request.url.toString(), 'https://api.example.com/base/notes');
    expect(request.headers, {
      'content-type': 'text/plain',
      'authorization': 'Bearer t',
    });
    expect(text(request), 'n');
    expect(
      '$request',
      'IgataRawRequest(PUT https://api.example.com/base/notes)',
    );
    final mirrored = request.copyWith(
      url: Uri.parse('https://mirror.example.com/notes'),
    );
    expect(mirrored.method, 'PUT');
    expect(mirrored.url.toString(), 'https://mirror.example.com/notes');
    expect(mirrored.headers, request.headers);
    expect(mirrored.body, request.body);
    expect(mirrored.bodyStream, isNull);
    expect(request.copyWith(method: 'POST').method, 'POST');
    final stream = Stream.value([1]);
    final streaming = request.copyWith(bodyStream: stream, context: 'c');
    expect(streaming.bodyStream, same(stream));
    expect(streaming.context, 'c');
    // `null` takes a value away; one left out is kept.
    final buffered = streaming.copyWith(
      body: Uint8List.fromList([1]),
      bodyStream: null,
    );
    expect(buffered.body, [1]);
    expect(buffered.bodyStream, isNull);
    expect(buffered.context, 'c');
    final empty = buffered.copyWith(body: null, context: null);
    expect(empty.body, isNull);
    expect(empty.context, isNull);
    expect(empty.headers, request.headers);
    // A context is any value, also the one every `const Object()` is.
    final marked = streaming.copyWith(context: const Object());
    expect(marked.context, same(const Object()));
  });

  test('operations that differ in a header, a cookie or the body are not '
      'equal', () {
    const a = SendHeadersOperation(xRequestId: 'a', session: 's');
    const b = SendHeadersOperation(xRequestId: 'b', session: 's');
    const c = SendHeadersOperation(xRequestId: 'a', session: 't');
    expect(a, isNot(b));
    expect(a, isNot(c));
    expect(a, const SendHeadersOperation(xRequestId: 'a', session: 's'));
    const note = PutNoteOperation(body: 'x');
    expect(note, isNot(const PutNoteOperation(body: 'y')));
    final cache = {note: 1};
    expect(cache[const PutNoteOperation(body: 'x')], 1);
  });

  test('header and cookie parameters', () {
    expect(
      const SendHeadersOperation(
        // In 3.1, a header's simple style is RFC 6570's: percent-encoded.
        xRequestId: 'a b"',
        xTags: ['a', 'b,c'],
        xColor: color,
        xColorExploded: color,
        xPoint: Point(x: 1, y: 2),
        session: 's 1/2',
        trail: ['x', 'y'],
        prefs: ['p', 'q'],
        window: Point(x: 3, y: 4),
        xFilter: Filter(name: 'n'),
        color: color,
        tint: color,
        crumbs: ['a b', '%7E'],
        flavor: color,
        picks: Filter(name: 'n'),
      ).toRawRequest(null).headers,
      {
        'x-request-id': 'a%20b%22',
        'x-tags': 'a,b%2Cc',
        'x-color': 'R,100,G,200,B,150',
        'x-color-exploded': 'R=100,G=200,B=150',
        'x-point': 'x=1&y=2',
        'x-filter': 'name,n',
        // The form style is RFC 6570's, exploded with `&`, percent-encoded;
        // the cookie style is RFC 6265's, with `; `, as given.
        'cookie':
            'session=s%201%2F2; trail=x&trail=y; prefs=p,q; '
            'window=x%3D3%26y%3D4; R=100&G=200&B=150; '
            'tint=R,100,G,200,B,150; crumbs=a b; crumbs=%7E; '
            'flavor=R,100,G,200,B,150; picks=name,n',
      },
    );
    // An empty array or object is undefined: no header, no cookie.
    expect(
      const SendHeadersOperation(
        xRequestId: 'abc',
        xTags: [],
        session: 's',
        trail: [],
        xFilter: Filter(),
        picks: Filter(),
      ).toRawRequest(null).headers,
      {'x-request-id': 'abc', 'cookie': 'session=s'},
    );
  });

  test('a null item or field of a query, a header or a cookie is left out, '
      'and a key is written as a value is', () {
    final request = const SearchLabelsOperation(
      names: ['x', null, 'y'],
      flat: {'a': '1', 'b': null},
      labels: {'c': null, 'd': '2'},
      deep: {
        'e': null,
        'f': {'g': null, 'h': 3},
        'i': ['z', null],
      },
      xNames: ['x', null],
      xLabels: {'a b': '1', 'c': null},
      trail: ['x', null],
      prefs: {'a/b': '1', 'c': null},
      raw: {'a/b': '1/2', 'c': null},
    ).toRawRequest(null);
    expect(
      request.url.toString(),
      '/labels/search?names=x&names=y&flat=a,1&d=2'
      '&deep%5Bf%5D%5Bh%5D=3&deep%5Bi%5D=z',
    );
    expect(request.headers, {
      'x-names': 'x',
      'x-labels': 'a%20b,1',
      'cookie': 'trail=x; a%2Fb=1; a/b=1/2',
    });
  });

  group('bodies', () {
    test('text', () {
      final request = const PutNoteOperation(body: 'héllo').toRawRequest(null);
      expect(request.method, 'PUT');
      expect(request.headers, {'content-type': 'text/plain'});
      expect(text(request), 'héllo');
    });

    test('binary', () {
      final bytes = Uint8List.fromList([0, 1, 255]);
      final request = PutBlobOperation(
        body: IgataBinaryContent(bytes, filename: 'a.bin', contentType: 'a/b'),
      ).toRawRequest(null);
      expect(request.headers, {'content-type': 'application/octet-stream'});
      expect(request.body, [0, 1, 255]);
      expect(request.bodyStream, isNull);
    });

    test(
      'binary, of a stream: the stream, with its length where known',
      () async {
        final request = PutBlobOperation(
          body: IgataBinaryContent.stream(
            Stream.fromIterable([
              [0, 1],
              [255],
            ]),
            length: 3,
          ),
        ).toRawRequest(null);
        expect(request.headers, {
          'content-type': 'application/octet-stream',
          'content-length': '3',
        });
        expect(request.body, isNull);
        expect(await request.bodyStream!.toList(), [
          [0, 1],
          [255],
        ]);
        final unknown = PutBlobOperation(
          body: IgataBinaryContent.stream(Stream.value([1])),
        ).toRawRequest(null);
        expect(unknown.headers, {'content-type': 'application/octet-stream'});
        expect(await streamed(unknown), [1]);
      },
    );

    test('a form', () {
      final request = const PostFormOperation(
        body: PostFormRequest(name: 'a b', tags: ['x', 'y'], ids: [1, 2]),
      ).toRawRequest(null);
      expect(request.headers, {
        'content-type': 'application/x-www-form-urlencoded',
      });
      expect(text(request), 'name=a%20b&tags=x&tags=y&ids=1,2');
      expect(
        text(
          const PostFormOperation(body: PostFormRequest(name: 'n'))
              .toRawRequest(null),
        ),
        'name=n',
      );
    });

    test("a form's object is its JSON, but where its encoding states a "
        'style', () {
      const operation = PostFormOperation(
        body: PostFormRequest(
          owner: Filter(name: 'a b', tags: ['x']),
          points: [Point(x: 1, y: 2), Point(x: 3, y: 4)],
          color: color,
        ),
      );
      expect(
        text(operation.toRawRequest(null)),
        'owner=%7B%22name%22%3A%22a%20b%22%2C%22tags%22%3A%5B%22x%22%5D%7D'
        '&points=%7B%22x%22%3A1%2C%22y%22%3A2%7D'
        '&points=%7B%22x%22%3A3%2C%22y%22%3A4%7D'
        '&R=100&G=200&B=150',
      );
    });

    test('multipart', () {
      final request = UploadOperation(
        body: UploadRequest(
          title: 'T',
          file: IgataBinaryContent(Uint8List.fromList(utf8.encode('PDF'))),
          point: const Point(x: 1, y: 2),
          count: 3,
          labels: const ['a', 'b'],
        ),
      ).toRawRequest(null);
      expect(parts(request), [
        [
          {'content-disposition': 'form-data; name="title"'},
          'T',
        ],
        [
          {
            'content-disposition': 'form-data; name="file"; filename="blob"',
            'content-type': 'application/octet-stream',
          },
          'PDF',
        ],
        [
          {
            'content-disposition': 'form-data; name="point"',
            'content-type': 'application/json',
          },
          '{"x":1,"y":2}',
        ],
        [
          {'content-disposition': 'form-data; name="count"'},
          '3',
        ],
        [
          {'content-disposition': 'form-data; name="labels"'},
          'a',
        ],
        [
          {'content-disposition': 'form-data; name="labels"'},
          'b',
        ],
      ]);
      expect(
        parts(
          UploadOperation(
            body: UploadRequest(
              file: IgataBinaryContent(Uint8List(0)),
              caption: const IgataPresent(null),
            ),
          ).toRawRequest(null),
        ),
        [
          [
            {
              'content-disposition': 'form-data; name="file"; filename="blob"',
              'content-type': 'application/octet-stream',
            },
            '',
          ],
        ],
      );
    });

    test('multipart, of a union: the parts of its variant', () {
      final request = SendSheetOperation(
        body: SendSheetRequestObject1(
          sheet: IgataBinaryContent(Uint8List.fromList(utf8.encode('S'))),
          x: 1,
          y: 2,
        ),
      ).toRawRequest(null);
      expect(parts(request), [
        [
          {
            'content-disposition': 'form-data; name="sheet"; filename="blob"',
            'content-type': 'application/octet-stream',
          },
          'S',
        ],
        [
          {'content-disposition': 'form-data; name="x"'},
          '1',
        ],
        [
          {'content-disposition': 'form-data; name="y"'},
          '2',
        ],
      ]);
    });

    test("multipart, a file part of its content's name and media type", () {
      final request = UploadOperation(
        body: UploadRequest(
          file: IgataBinaryContent(
            Uint8List.fromList(utf8.encode('PDF')),
            filename: 'a "b".pdf',
            contentType: 'application/pdf',
          ),
        ),
      ).toRawRequest(null);
      expect(parts(request), [
        [
          {
            'content-disposition':
                'form-data; name="file"; filename="a %22b%22.pdf"',
            'content-type': 'application/pdf',
          },
          'PDF',
        ],
      ]);
    });

    test('multipart, a file name with a line break is one line', () {
      final request = UploadOperation(
        body: UploadRequest(
          file: IgataBinaryContent(Uint8List(0), filename: 'a\r\nb'),
        ),
      ).toRawRequest(null);
      expect(parts(request), [
        [
          {
            'content-disposition':
                'form-data; name="file"; filename="a%0D%0Ab"',
            'content-type': 'application/octet-stream',
          },
          '',
        ],
      ]);
    });

    test('multipart, each with a boundary of its own', () {
      final operation = UploadOperation(
        body: UploadRequest(file: IgataBinaryContent(Uint8List(0))),
      );
      expect(
        operation.toRawRequest(null).headers['content-type'],
        isNot(operation.toRawRequest(null).headers['content-type']),
      );
    });

    test('multipart, a media type with a line break throws ArgumentError', () {
      final request = UploadOperation(
        body: UploadRequest(
          file: IgataBinaryContent(
            Uint8List(0),
            contentType: 'text/plain\r\nX-Other: b',
          ),
        ),
      );
      expect(
        () => request.toRawRequest(null),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'content-type')
              .having((e) => e.message, 'message', 'a line break in a header'),
        ),
      );
    });

    test('multipart, with a part of a stream: a stream', () async {
      final request = UploadOperation(
        body: UploadRequest(
          title: 'T',
          file: IgataBinaryContent.stream(
            Stream.fromIterable([utf8.encode('PD'), utf8.encode('F')]),
            length: 3,
          ),
          count: 1,
        ),
      ).toRawRequest(null);
      expect(request.body, isNull);
      final bytes = await streamed(request);
      expect(request.headers['content-length'], '${bytes.length}');
      expect(parts(request, bytes), [
        [
          {'content-disposition': 'form-data; name="title"'},
          'T',
        ],
        [
          {
            'content-disposition': 'form-data; name="file"; filename="blob"',
            'content-type': 'application/octet-stream',
          },
          'PDF',
        ],
        [
          {'content-disposition': 'form-data; name="count"'},
          '1',
        ],
      ]);
      final unknown = UploadOperation(
        body: UploadRequest(
          file: IgataBinaryContent.stream(Stream.value(utf8.encode('PDF'))),
        ),
      ).toRawRequest(null);
      expect(unknown.headers.keys, ['content-type']);
      expect(parts(unknown, await streamed(unknown)), [
        [
          {
            'content-disposition': 'form-data; name="file"; filename="blob"',
            'content-type': 'application/octet-stream',
          },
          'PDF',
        ],
      ]);
    });

    test("multipart, a part of the media type its field's encoding names", () {
      List<int> bytes(String text) => utf8.encode(text);
      final request = AttachOperation(
        body: AttachRequest(
          sdp: 'v=0',
          scan: IgataBinaryContent(Uint8List.fromList(bytes('S'))),
          photos: [
            IgataBinaryContent(
              Uint8List.fromList(bytes('P')),
              filename: 'p.jpg',
              contentType: 'image/jpeg',
            ),
            IgataBinaryContent(Uint8List.fromList(bytes('Q'))),
          ],
          meta: const Point(x: 1, y: 2),
          notes: 'n',
          raw: IgataBinaryContent(
            Uint8List.fromList(bytes('R')),
            contentType: 'text/csv',
          ),
        ),
      ).toRawRequest(null);
      expect(parts(request), [
        [
          {
            'content-disposition': 'form-data; name="sdp"',
            'content-type': 'application/sdp',
          },
          'v=0',
        ],
        [
          {
            'content-disposition': 'form-data; name="scan"; filename="blob"',
            'content-type': 'image/png',
          },
          'S',
        ],
        [
          {
            'content-disposition': 'form-data; name="photos"; filename="p.jpg"',
            'content-type': 'image/jpeg',
          },
          'P',
        ],
        [
          {
            'content-disposition': 'form-data; name="photos"; filename="blob"',
            'content-type': 'application/octet-stream',
          },
          'Q',
        ],
        [
          {
            'content-disposition': 'form-data; name="meta"',
            'content-type': 'application/vnd.point+json',
          },
          '{"x":1,"y":2}',
        ],
        [
          {'content-disposition': 'form-data; name="notes"'},
          'n',
        ],
        [
          {
            'content-disposition': 'form-data; name="raw"; filename="blob"',
            'content-type': 'text/csv',
          },
          'R',
        ],
      ]);
      expect(
        parts(
          AttachOperation(
            body: AttachRequest(
              scan: IgataBinaryContent(
                Uint8List.fromList(bytes('S')),
                contentType: 'image/webp',
              ),
            ),
          ).toRawRequest(null),
        ),
        [
          [
            {
              'content-disposition': 'form-data; name="scan"; filename="blob"',
              'content-type': 'image/webp',
            },
            'S',
          ],
        ],
      );
    });

    test('of several media types, the one of its variant', () {
      final json = const PostNoteOperation(
        body: PostNoteBodyJson(Point(x: 1, y: 2)),
      ).toRawRequest(null);
      expect(json.headers, {'content-type': 'application/json'});
      expect(jsonDecode(text(json)), {'x': 1, 'y': 2});
      final plain = const PostNoteOperation(body: PostNoteBodyText('hi'))
          .toRawRequest(null);
      expect(plain.headers, {'content-type': 'text/plain'});
      expect(text(plain), 'hi');
    });

    test('of several media types, null is the first that admits it', () {
      expect(PutLabelsBody.fromJson(null), const PutLabelsBodyJson(null));
    });

    test('one not required may be left out', () {
      final request = const PostNoteOperation().toRawRequest(null);
      expect(request.method, 'POST');
      expect(request.headers, isEmpty);
      expect(request.body, isNull);
    });
  });

  group('the media type a body is sent as', () {
    test('is the first of several, or the one contentType names', () {
      expect(
        const RenderMarkdownOperation(body: '# a').toRawRequest(null).headers,
        {'content-type': 'text/plain'},
      );
      final named = const RenderMarkdownOperation(
        body: '# a',
        contentType: 'Text/X-Markdown; charset=utf-8',
      ).toRawRequest(null);
      expect(named.headers, {'content-type': 'Text/X-Markdown; charset=utf-8'});
      expect(text(named), '# a');
    });

    test("is one a range covers, or the range's default", () {
      final png = PutImageOperation(
        body: IgataBinaryContent(Uint8List.fromList([1])),
        contentType: 'image/png',
      ).toRawRequest(null);
      expect(png.headers, {'content-type': 'image/png'});
      expect(png.body, [1]);
      const point = Point(x: 1, y: 2);
      expect(
        const PutAnythingOperation(body: point).toRawRequest(null).headers,
        {'content-type': 'application/json'},
      );
      final vendor = const PutAnythingOperation(
        body: point,
        contentType: 'application/vnd.point+json',
      ).toRawRequest(null);
      expect(vendor.headers, {'content-type': 'application/vnd.point+json'});
      expect(jsonDecode(text(vendor)), {'x': 1, 'y': 2});
      expect(
        const PostPartsOperation(body: point)
            .toRawRequest(null)
            .headers['content-type'],
        startsWith('multipart/form-data; boundary='),
      );
      expect(
        const PostPartsOperation(
          body: point,
          contentType: 'multipart/mixed',
        ).toRawRequest(null).headers['content-type'],
        startsWith('multipart/mixed; boundary='),
      );
    });

    test("is the variant's", () {
      expect(
        const PostImageOperation(body: PostImageBodyJson(Point(x: 1, y: 2)))
            .toRawRequest(null)
            .headers,
        {'content-type': 'application/json'},
      );
      expect(
        PostImageOperation(
          body: PostImageBodyBytes(IgataBinaryContent(Uint8List(0))),
          contentType: 'image/jpeg',
        ).toRawRequest(null).headers,
        {'content-type': 'image/jpeg'},
      );
    });

    test('throws ArgumentError where the body cannot be sent as it', () {
      Matcher invalid(String message) => throwsA(
        isA<ArgumentError>()
            .having((e) => e.name, 'name', 'contentType')
            .having((e) => e.message, 'message', message),
      );
      expect(
        () =>
            PutImageOperation(body: IgataBinaryContent(Uint8List(0)))
                .toRawRequest(null),
        invalid('image/* names no media type to send'),
      );
      expect(
        () => PutImageOperation(
          body: IgataBinaryContent(Uint8List(0)),
          contentType: 'image/*',
        ).toRawRequest(null),
        invalid('is a range, not a media type'),
      );
      expect(
        () => PutImageOperation(
          body: IgataBinaryContent(Uint8List(0)),
          contentType: 'images/png',
        ).toRawRequest(null),
        invalid('is not image/*'),
      );
      expect(
        () =>
            PutMediaOperation(body: IgataBinaryContent(Uint8List(0)))
                .toRawRequest(null),
        invalid('image/* names no media type to send'),
      );
      expect(
        () => PutMediaOperation(
          body: IgataBinaryContent(Uint8List(0)),
          contentType: 'text/plain',
        ).toRawRequest(null),
        invalid('is not image/*, audio/* or video/*'),
      );
      expect(
        () => const RenderMarkdownOperation(
          body: '',
          contentType: 'text/html',
        ).toRawRequest(null),
        invalid('is not text/plain or text/x-markdown'),
      );
      expect(
        () => const PostImageOperation(
          body: PostImageBodyJson(Point(x: 1, y: 2)),
          contentType: 'image/png',
        ).toRawRequest(null),
        invalid('is not application/json'),
      );
      expect(
        () => const PutAnythingOperation(
          body: Point(x: 1, y: 2),
          contentType: '',
        ).toRawRequest(null),
        invalid('is not */*'),
      );
    });

    test('is not checked without a body', () {
      expect(
        const PostPartsOperation(contentType: 'text/plain').toRawRequest(null),
        isA<IgataRawRequest>().having((r) => r.body, 'body', isNull),
      );
    });
  });

  test('operations of equal values are equal', () {
    final pairs = <(Object, Object)>[
      (
        const SearchOperation(q: 'x', tags: ['a'], color: color),
        SearchOperation(
          q: 'x',
          tags: ['a'],
          color: Color(r: 100, g: 200, b: 150),
        ),
      ),
      (
        PutBlobOperation(body: IgataBinaryContent(Uint8List.fromList([1, 2]))),
        PutBlobOperation(body: IgataBinaryContent(Uint8List.fromList([1, 2]))),
      ),
      (
        UploadOperation(
          body: UploadRequest(
            file: IgataBinaryContent(Uint8List.fromList([1])),
            labels: const ['a'],
          ),
        ),
        UploadOperation(
          body: UploadRequest(
            file: IgataBinaryContent(Uint8List.fromList([1])),
            labels: const ['a'],
          ),
        ),
      ),
      (
        const PostNoteOperation(body: PostNoteBodyJson(Point(x: 1, y: 2))),
        PostNoteOperation(body: PostNoteBodyJson(Point(x: 1, y: 2))),
      ),
      (
        const RenderMarkdownOperation(body: 'a', contentType: 'text/plain'),
        RenderMarkdownOperation(body: 'a', contentType: 'text/plain'),
      ),
      (
        PutPairsOperation(
          body: [
            Pair(['a'], 1),
          ],
        ),
        PutPairsOperation(
          body: [
            Pair(['a'], 1),
          ],
        ),
      ),
    ];
    for (final (a, b) in pairs) {
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    }
    expect(
      const SearchOperation(q: 'x', tags: ['a']),
      isNot(const SearchOperation(q: 'x', tags: ['b'])),
    );
    expect(
      const SearchOperation(q: 'x'),
      isNot(const SearchOperation(q: 'x', tags: [])),
    );
    expect(
      const RenderMarkdownOperation(body: 'a'),
      isNot(
        const RenderMarkdownOperation(body: 'a', contentType: 'text/plain'),
      ),
    );
    expect(
      PutPairsOperation(
        body: [
          Pair(['a'], 1),
        ],
      ),
      isNot(
        PutPairsOperation(
          body: [
            Pair(['b'], 1),
          ],
        ),
      ),
    );
  });

  group('binary content', () {
    Uint8List bytes(List<int> values) => Uint8List.fromList(values);

    test('is equal by its bytes, or the same stream, and the rest', () {
      final stream = Stream.value([1]);
      final pairs = [
        (
          IgataBinaryContent(bytes([1, 2]), filename: 'a', contentType: 'b'),
          IgataBinaryContent(bytes([1, 2]), filename: 'a', contentType: 'b'),
        ),
        (
          IgataBinaryContent.stream(stream, length: 1),
          IgataBinaryContent.stream(stream, length: 1),
        ),
      ];
      for (final (a, b) in pairs) {
        expect(a, b);
        expect(a.hashCode, b.hashCode);
      }
      final others = [
        (IgataBinaryContent(bytes([1, 2])), IgataBinaryContent(bytes([1, 3]))),
        (IgataBinaryContent(bytes([1, 2])), IgataBinaryContent(bytes([3, 2]))),
        (IgataBinaryContent(bytes([1, 2])), IgataBinaryContent(bytes([1]))),
        (
          IgataBinaryContent(bytes([1])),
          IgataBinaryContent.stream(Stream.value([1]), length: 1),
        ),
        (
          IgataBinaryContent.stream(stream),
          IgataBinaryContent.stream(Stream.value([1])),
        ),
        (
          IgataBinaryContent(bytes([])),
          IgataBinaryContent(bytes([]), filename: 'a'),
        ),
        (
          IgataBinaryContent(bytes([])),
          IgataBinaryContent(bytes([]), contentType: 'b'),
        ),
      ];
      for (final (a, b) in others) {
        expect(a, isNot(b));
      }
      expect(IgataBinaryContent(bytes([])), isNot(bytes([])));
    });

    test('reads back what it was given', () {
      final content = IgataBinaryContent(
        bytes([1, 2, 3]),
        filename: 'cat.png',
        contentType: 'image/png',
      );
      expect(content.bytes, [1, 2, 3]);
      expect(content.stream, isNull);
      expect(content.length, 3);
      expect(content.filename, 'cat.png');
      expect(content.contentType, 'image/png');
      expect('$content', 'IgataBinaryContent(3 bytes, cat.png, image/png)');
      final stream = Stream.value([1]);
      final streamed = IgataBinaryContent.stream(stream);
      expect(streamed.bytes, isNull);
      expect(streamed.stream, same(stream));
      expect(streamed.length, isNull);
      expect('$streamed', 'IgataBinaryContent(? bytes)');
    });

    test('is decoded as it is', () {
      final file = IgataBinaryContent(bytes([1]));
      expect(UploadRequest.fromJson({'file': file}).file, same(file));
      expect(
        () => UploadRequest.fromJson({'file': 'x'}),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            r'$.file: expected binary content, got a string',
          ),
        ),
      );
    });
  });
}
