import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

final base = Uri.parse('https://api.example.com/base');

/// The UTF-8 bytes of [text].
Uint8List bytes(String text) => Uint8List.fromList(utf8.encode(text));

/// [request] as the receiver's HTTP server gives it: the body's bytes in
/// `body`, read from its body stream where it has one.
Future<RawRequest> received(RawRequest request) async {
  final stream = request.bodyStream;
  return RawRequest(
    method: request.method,
    url: request.url,
    headers: request.headers,
    body: stream == null
        ? request.body
        : Uint8List.fromList([
            for (final chunk in await stream.toList()) ...chunk,
          ]),
  );
}

/// A request to the receiver with [query], [headers] and the bytes of
/// [body] (its UTF-8 bytes where it is a string).
RawRequest request({
  String query = '',
  Map<String, String> headers = const {},
  Object? body,
}) => RawRequest(
  method: 'POST',
  url: Uri.parse('https://receiver.example.com/hook?$query'),
  headers: headers,
  body: switch (body) {
    final String text => bytes(text),
    final List<int> list => Uint8List.fromList(list),
    _ => null,
  },
);

/// The request of the `params` webhook with the parameters it requires,
/// [query] after them, and [headers] and [cookie] more.
PostParamsWebhook params({
  String query = '',
  Map<String, String> headers = const {},
  String cookie = '',
}) => PostParamsWebhook.fromRawRequest(
  request(
    query: 'id=1&$query',
    headers: {'x-name': 'n', 'cookie': 'session=s; $cookie', ...headers},
  ),
);

/// A multipart request whose parts are [parts] (each its head and its
/// text), between `--b` delimiters.
RawRequest multipart(
  List<(String, String)> parts, {
  String contentType = 'multipart/form-data; boundary=b',
}) => request(
  headers: {'content-type': contentType},
  body:
      '${[for (final (head, text) in parts) '--b\r\n$head\r\n\r\n$text\r\n'].join()}'
      '--b--\r\n',
);

/// Matches the [RequestParameterException] for the parameter [name] at
/// [location] with [message].
Matcher parameterException(String location, String name, String message) =>
    throwsA(
      isA<RequestParameterException>()
          .having((e) => e.location, 'location', location)
          .having((e) => e.name, 'name', name)
          .having((e) => e.message, 'message', message),
    );

/// Matches a [RequestBodyException] with [message].
Matcher bodyException(String message) => throwsA(
  isA<RequestBodyException>().having((e) => e.message, 'message', message),
);

void main() {
  group('parameters', () {
    test('are read as an operation sends them', () {
      const operation = PostParamsOperation(
        id: 7,
        xName: 'Tama',
        session: 's+1 é',
        name: 'a&b=c é',
        flag: true,
        ratio: 1.5,
        mode: Mode.slow,
        level: Level.$2,
        on: On.true$,
        scale: Scale.$0_5,
        ids: [1, 2],
        csv: [3, 4],
        spaced: ['a', 'c'],
        piped: [5, 6],
        pair: Pair(7, 'seven'),
        matrix: [
          [1, 2],
          [3],
        ],
        color: Color(r: 1, g: 2),
        shade: Color(r: 3, g: 4),
        filter: Filter(
          name: 'a b',
          owner: Owner(name: 'Ann', age: 3),
          tags: [1, 2],
        ),
        labels: Labels(name: 'n', additionalProperties: {'x': 1}),
        invite: GuildInvite(guild: 5, notify: true),
        counts: {'a': 1, 'b': 2},
        either: EitherString('x'),
        any: 'y',
        json: '{"R": 1}',
        form: Color(r: 5, g: 6),
        xIds: [8, 9],
        xColor: Color(r: 10, g: 11),
        xForm: Color(r: 12, g: 13),
        prefs: ['p', 'q'],
        theme: Color(r: 14, g: 15),
      );
      final hook = PostParamsWebhook.fromRawRequest(
        operation.toRawRequest(base),
      );
      const expected = PostParamsWebhook(
        id: 7,
        xName: 'Tama',
        session: 's+1 é',
        name: 'a&b=c é',
        flag: true,
        ratio: 1.5,
        mode: Mode.slow,
        level: Level.$2,
        on: On.true$,
        scale: Scale.$0_5,
        ids: [1, 2],
        csv: [3, 4],
        spaced: ['a', 'c'],
        piped: [5, 6],
        pair: Pair(7, 'seven'),
        matrix: [
          [1, 2],
          [3],
        ],
        color: Color(r: 1, g: 2),
        shade: Color(r: 3, g: 4),
        filter: Filter(
          name: 'a b',
          owner: Owner(name: 'Ann', age: 3),
          tags: [1, 2],
        ),
        labels: Labels(name: 'n', additionalProperties: {'x': 1}),
        invite: GuildInvite(guild: 5, notify: true),
        counts: {'a': 1, 'b': 2},
        either: EitherString('x'),
        any: 'y',
        json: '{"R": 1}',
        form: Color(r: 5, g: 6),
        xIds: [8, 9],
        xColor: Color(r: 10, g: 11),
        xForm: Color(r: 12, g: 13),
        prefs: ['p', 'q'],
        theme: Color(r: 14, g: 15),
      );
      expect(hook, expected);
      expect(hook.hashCode, expected.hashCode);
      expect(
        hook,
        isNot(const PostParamsWebhook(id: 7, xName: 'Tama', session: 's')),
      );
      expect('$hook', 'PostParamsWebhook(POST params)');
    });

    test('a parameter the request does not have is null', () {
      expect(
        params(),
        const PostParamsWebhook(id: 1, xName: 'n', session: 's'),
      );
    });

    test('a required parameter the request does not have throws', () {
      expect(
        () => PostParamsWebhook.fromRawRequest(
          request(headers: {'x-name': 'n', 'cookie': 'session=s'}),
        ),
        parameterException('query', 'id', 'missing'),
      );
      expect(
        () => PostParamsWebhook.fromRawRequest(
          request(query: 'id=1', headers: {'cookie': 'session=s'}),
        ),
        parameterException('header', 'X-Name', 'missing'),
      );
      expect(
        () => PostParamsWebhook.fromRawRequest(
          request(query: 'id=1', headers: {'x-name': 'n'}),
        ),
        parameterException('cookie', 'session', 'missing'),
      );
    });

    test('RequestParameterException says where the parameter is', () {
      try {
        params(query: 'flag=yes');
        fail('read');
      } on RequestParameterException catch (e) {
        expect(e.cause, isA<FormatException>());
        expect(e.request.url.query, 'id=1&flag=yes');
        expect(
          '$e',
          r'RequestParameterException (query flag): $: expected a boolean, got '
              'a string',
        );
      }
      try {
        PostParamsWebhook.fromRawRequest(request(query: 'id=1'));
        fail('read');
      } on RequestParameterException catch (e) {
        expect(e.cause, isNull);
        expect('$e', 'RequestParameterException (header X-Name): missing');
      }
    });

    test('a value is the first, decoded (+ a space), empty without =', () {
      final hook = params(query: 'name=a+b%2B&name=c&&any');
      expect(hook.name, 'a b+');
      expect(hook.any, '');
      expect(
        () => params(query: 'flag'),
        parameterException(
          'query',
          'flag',
          r'$: expected a boolean, got a string',
        ),
      );
    });

    test('a number or boolean is the JSON value its text writes, or else the text, which its type rejects', () {
      final hook = params(query: 'ratio=-2e3&flag=false&level=1&scale=1');
      expect(hook.ratio, -2000);
      expect(hook.flag, isFalse);
      expect(hook.level, Level.$1);
      expect(hook.scale, Scale.$1);
      for (final (query, name, message) in [
        ('ratio=x', 'ratio', r'$: expected a number, got a string'),
        ('flag=1', 'flag', r'$: expected a boolean, got a string'),
        ('level=3', 'level', r'$: expected one of 1, 2, got a number'),
        (
          'mode=medium',
          'mode',
          r'$: expected one of "fast", "slow", got a string',
        ),
        ('on=false', 'on', r'$: expected one of true, got a boolean'),
        ('ids=1&ids=x', 'ids', r'$[1]: expected an integer, got a string'),
        ('csv=1,x', 'csv', r'$[1]: expected an integer, got a string'),
        ('counts=a,x', 'counts', r'$.a: expected an integer, got a string'),
      ]) {
        expect(
          () => params(query: query),
          parameterException('query', name, message),
        );
      }
      expect(
        () => PostParamsWebhook.fromRawRequest(
          request(
            query: 'id=1.5',
            headers: {'x-name': 'n', 'cookie': 'session=s'},
          ),
        ),
        parameterException(
          'query',
          'id',
          r'$: expected an integer, got a number',
        ),
      );
    });

    test("a union's value and Object?'s are the text", () {
      final hook = params(query: 'either=5&any=5');
      expect(hook.either, const EitherString('5'));
      expect(hook.any, '5');
    });

    test('an array is its values, or its value split at its delimiter', () {
      final hook = params(
        query: 'ids=1&ids=2&csv=1,2&spaced=a%20b+c&piped=1%7C2|3&pair=1,a%2Cb',
      );
      expect(hook.ids, [1, 2]);
      expect(hook.csv, [1, 2]);
      expect(hook.spaced, ['a', 'b', 'c']);
      expect(hook.piped, [1, 2, 3]);
      expect(hook.pair, const Pair(1, 'a,b'));
      expect(params(query: 'spaced=').spaced, ['']);
      expect(
        () => params(query: 'pair=1'),
        parameterException(
          'query',
          'pair',
          r'$: expected an array of 2 items, got an array',
        ),
      );
    });

    test('an array or object in an array is its JSON text', () {
      expect(params(query: 'matrix=%5B1%2C2%5D,%5B%5D').matrix, [
        [1, 2],
        <int>[],
      ]);
      expect(
        () => params(query: 'matrix=%5B1,2%5D'),
        parameterException('query', 'matrix', r'$: not JSON'),
      );
    });

    test('an object is its keys and values', () {
      expect(params(query: 'color=R,1,G,2').color, const Color(r: 1, g: 2));
      expect(params(query: 'counts=a%2Cb,1').counts, {'a,b': 1});
      expect(
        () => params(query: 'color=R,1,G'),
        parameterException('query', 'color', r'$: expected keys and values'),
      );
    });

    test('an exploded object is every key of the query that no other parameter has', () {
      final hook = params(
        query: 'R=1&G=2&ids=3&filter%5Bname%5D=f&color%5Bx%5D=1',
      );
      expect(hook.shade, const Color(r: 1, g: 2));
      expect(hook.ids, [3]);
      expect(hook.filter, const Filter(name: 'f'));
      expect(params(query: 'utm=1').shade, const Color());
      expect(params(cookie: 'R=1; G=2').theme, const Color(r: 1, g: 2));
    });

    test('deepObject is its name[key] keys, nested and repeated', () {
      final hook = params(
        query:
            'filter%5Bname%5D=a+b&filter%5Bowner%5D%5Bname%5D=Ann'
            '&filter%5Bowner%5D%5Bage%5D=3&filter%5Btags%5D=1'
            '&filter%5Btags%5D=2&filter%5Btags%5D=3&filter=x&filter%5B=y',
      );
      expect(
        hook.filter,
        const Filter(
          name: 'a b',
          owner: Owner(name: 'Ann', age: 3),
          tags: [1, 2, 3],
        ),
      );
      expect(params(query: 'filter[tags]=1').filter, const Filter(tags: [1]));
      expect(
        () => params(query: 'filter[owner][age]=1&filter[owner][age]=2'),
        parameterException(
          'query',
          'filter',
          r'$.owner.age: expected an integer, got an array',
        ),
      );
      expect(
        () => params(query: 'filter[owner]=x'),
        parameterException(
          'query',
          'filter',
          r'$.owner: expected an object, got a string',
        ),
      );
      expect(
        params(query: 'labels[name]=1&labels[x]=2').labels,
        const Labels(name: '1', additionalProperties: {'x': 2}),
      );
    });

    test('a union of objects is each key as the members that declare it', () {
      expect(
        params(query: 'invite[group]=g&invite[to]=a').invite,
        const GroupInvite(group: 'g', to: 'a'),
      );
      expect(
        params(
          query:
              'invite[guild]=1&invite[notify]=true&invite[to]=a&'
              'invite[to]=b',
        ).invite,
        const GuildInvite(guild: 1, notify: true, to: ['a', 'b']),
      );
      expect(
        () => params(query: 'invite[guild]=1&invite[to]=a'),
        parameterException(
          'query',
          'invite',
          r'$.to: expected an array, got a string',
        ),
      );
    });

    test('a header is read in the simple style', () {
      final hook = params(
        headers: {'x-ids': '1, 2', 'x-color': 'R=1,G=2', 'x-form': 'R=3&G=4'},
      );
      expect(hook.xIds, [1, 2]);
      expect(hook.xColor, const Color(r: 1, g: 2));
      expect(hook.xForm, const Color(r: 3, g: 4));
      expect(
        () => params(headers: {'x-ids': '1,x'}),
        parameterException(
          'header',
          'X-Ids',
          r'$[1]: expected an integer, got a string',
        ),
      );
    });

    test('a cookie is read from the cookie header, + a plus sign', () {
      final hook = params(cookie: 'prefs=a+b,c%20d');
      expect(hook.prefs, ['a+b', 'c d']);
      // The form style's exploded pairs are joined by &, as RFC 6570 does.
      expect(params(cookie: 'R=1&G=2').theme, const Color(r: 1, g: 2));
      // The cookie style is read as sent, not percent-decoded.
      final cookies = params(cookie: 'crumbs=a b; crumbs=%7E; flavor=R,1,G,2');
      expect(cookies.crumbs, ['a b', '%7E']);
      expect(cookies.flavor, const Color(r: 1, g: 2));
      expect(params(cookie: 'crumbs').crumbs, ['']);
      expect(
        PostParamsWebhook.fromRawRequest(
          request(
            query: 'id=1',
            headers: {'x-name': 'n', 'cookie': ' session=a+b ;;'},
          ),
        ).session,
        'a+b',
      );
    });

    test('a parameter defined by content is its text, but a form', () {
      final hook = params(
        query: 'json=%7B%22R%22%3A1%7D&form=R%3D1%26G%3D2%26R%3D3',
      );
      expect(hook.json, '{"R":1}');
      expect(hook.form, const Color(r: 1, g: 2));
      expect(params(query: 'form=').form, const Color());
    });

    test('a text that is not percent-encoded throws', () {
      expect(
        () => params(cookie: 'prefs=é'),
        parameterException('cookie', 'prefs', r'$: not percent-encoded'),
      );
      expect(
        () => params(headers: {'x-form': 'R=%zz'}),
        parameterException('header', 'X-Form', r'$: not percent-encoded'),
      );
      expect(params(headers: {'x-form': '%zz=1&R=1'}).xForm, const Color(r: 1));
    });

    test('the querystring is the whole query', () {
      const search = GetSearchOperation(
        q: Exploded(term: 'a b', color: Color(r: 1, g: 2)),
      );
      expect(
        GetSearchWebhook.fromRawRequest(search.toRawRequest(base)),
        const GetSearchWebhook(
          q: Exploded(term: 'a b', color: Color(r: 1, g: 2)),
        ),
      );
      expect(
        GetSearchWebhook.fromRawRequest(
          const GetSearchOperation().toRawRequest(base),
        ),
        const GetSearchWebhook(),
      );
      const raw = GetRawQueryOperation(q: 'a=1&b=%20');
      expect(
        GetRawQueryWebhook.fromRawRequest(raw.toRawRequest(base)),
        const GetRawQueryWebhook(q: 'a=1&b=%20'),
      );
      expect(
        GetRawQueryWebhook.fromRawRequest(
          const GetRawQueryOperation().toRawRequest(base),
        ),
        const GetRawQueryWebhook(),
      );
    });
  });

  group('a form body', () {
    test('is read as an operation sends it, by its encoding', () {
      const form = Form(
        term: 'a&b c',
        page: 2,
        ids: [1, 2],
        filter: Filter(
          name: 'n',
          owner: Owner(name: 'o', age: 5),
          tags: [7],
        ),
        tags: ['x', 'y'],
        additionalProperties: {'extra': 9},
      );
      expect(
        PostFormWebhook.fromRawRequest(
          const PostFormOperation(body: form).toRawRequest(base),
        ),
        const PostFormWebhook(body: form),
      );
    });

    test("an exploded object's are the keys of no other property", () {
      const body = Exploded(term: 't', color: Color(r: 1, g: 2));
      expect(
        PostFormExplodedWebhook.fromRawRequest(
          const PostFormExplodedOperation(body: body).toRawRequest(base),
        ),
        const PostFormExplodedWebhook(body: body),
      );
    });

    test('without properties is each field as its text', () {
      final hook = PostFormAnyWebhook.fromRawRequest(
        const PostFormAnyOperation(
          body: {
            'a': 'x y',
            'b': [1, 2],
            'c': true,
          },
        ).toRawRequest(base),
      );
      expect(hook.body, {
        'a': 'x y',
        'b': ['1', '2'],
        'c': 'true',
      });
      expect(
        PostAnythingWebhook.fromRawRequest(
          const PostAnythingOperation(
            body: PostAnythingBodyForm({
              'a': 1,
              'b': ['x', 'y'],
            }),
          ).toRawRequest(base),
        ).body,
        {
          'a': '1',
          'b': ['x', 'y'],
        },
      );
    });

    test(
      'of a union of objects is each key as the members that declare it',
      () {
        for (final invite in const <Invite>[
          GroupInvite(group: 'g', to: 'a b'),
          GuildInvite(guild: 1, notify: true, to: ['a', 'b']),
        ]) {
          expect(
            PostInviteWebhook.fromRawRequest(
              PostInviteOperation(body: PostInviteBodyForm(invite))
                  .toRawRequest(base),
            ),
            PostInviteWebhook(body: invite),
          );
        }
        expect(
          () => PostInviteWebhook.fromRawRequest(
            const PostInviteOperation(
              body: PostInviteBodyForm(GuildInvite(guild: 1, to: ['a'])),
            ).toRawRequest(base),
          ),
          bodyException(r'$.to: expected an array, got a string'),
        );
      },
    );

    test('a value its type does not admit throws RequestBodyException', () {
      PostFormWebhook read(String text) =>
          PostFormWebhook.fromRawRequest(request(body: text));
      expect(read('term=a+b&page=2').body, const Form(term: 'a b', page: 2));
      expect(
        () => read('page=x'),
        bodyException(r'$.page: expected an integer, got a string'),
      );
      expect(
        () => read('extra=x'),
        bodyException(r'$.extra: expected an integer, got a string'),
      );
      expect(() => read('term=%'), bodyException(r'$: not percent-encoded'));
    });
  });

  group('a multipart body', () {
    test('is read as an operation sends it', () async {
      final body = PostUploadRequest(
        file: BinaryContent(
          bytes('PDF'),
          filename: 'a.pdf',
          contentType: 'application/pdf',
        ),
        files: [
          BinaryContent(
            bytes('1'),
            filename: '1.txt',
            contentType: 'text/plain',
          ),
          BinaryContent.stream(
            Stream.value(bytes('2')),
            filename: '2.txt',
            contentType: 'text/plain',
          ),
        ],
        name: 'Tama é',
        count: 3,
        flags: [true, false],
        owner: const Owner(name: 'Ann', age: 4),
        either: const EitherString('e'),
        any: const Present({
          'k': [1],
        }),
        pair: const Pair(1, 'one'),
        bag: const [
          'x',
          {'k': 1},
        ],
        additionalProperties: {'extra': 5},
      );
      final hook = PostUploadWebhook.fromRawRequest(
        await received(PostUploadOperation(body: body).toRawRequest(base)),
      );
      expect(
        hook.body,
        PostUploadWebhookBody(
          file: BinaryContent(
            bytes('PDF'),
            filename: 'a.pdf',
            contentType: 'application/pdf',
          ),
          files: [
            BinaryContent(
              bytes('1'),
              filename: '1.txt',
              contentType: 'text/plain',
            ),
            BinaryContent(
              bytes('2'),
              filename: '2.txt',
              contentType: 'text/plain',
            ),
          ],
          name: 'Tama é',
          count: 3,
          flags: [true, false],
          owner: const Owner(name: 'Ann', age: 4),
          either: const EitherString('e'),
          any: const Present({
            'k': [1],
          }),
          pair: const Pair(1, 'one'),
          bag: const [
            'x',
            {'k': 1},
          ],
          additionalProperties: {'extra': 5},
        ),
      );
    });

    test(
      "a union's value and Object?'s are a file, JSON or the text, by the part",
      () {
        final hook = PostUploadWebhook.fromRawRequest(
          multipart([
            ('Content-Disposition: form-data; name="either"', '5'),
            (
              'content-disposition: form-data; name="any"; filename="a.txt"\r\n'
                  'Content-Type: text/plain',
              'A',
            ),
            (
              'Content-Disposition: form-data; name="any"\r\n'
                  'Content-Type: application/problem+json',
              '{"a": 1}',
            ),
            ('Content-Disposition: form-data; name="any"', '[1]'),
          ]),
        );
        expect(hook.body.either, const EitherString('5'));
        expect(
          hook.body.any,
          Present([
            BinaryContent(
              bytes('A'),
              filename: 'a.txt',
              contentType: 'text/plain',
            ),
            {'a': 1},
            '[1]',
          ]),
        );
      },
    );

    test('without properties is each field as its text, or a file', () async {
      final hook = PostUploadAnyWebhook.fromRawRequest(
        await received(
          PostUploadAnyOperation(
            body: {
              'a': 'x',
              'b': [1, 2],
              'c': {'k': true},
              'f': BinaryContent(bytes('F'), filename: 'f.txt'),
            },
          ).toRawRequest(base),
        ),
      );
      expect(hook.body, {
        'a': 'x',
        'b': ['1', '2'],
        'c': {'k': true},
        'f': BinaryContent(
          bytes('F'),
          filename: 'f.txt',
          contentType: 'application/octet-stream',
        ),
      });
      expect(
        PostAnythingWebhook.fromRawRequest(
          const PostAnythingOperation(
            body: PostAnythingBodyMultipart({
              'a': 1,
              'b': {'k': true},
            }),
          ).toRawRequest(base),
        ).body,
        {
          'a': '1',
          'b': {'k': true},
        },
      );
    });

    test(
      'of a union of objects is each field as the members that declare it',
      () {
        for (final invite in const <Invite>[
          GroupInvite(group: 'g', to: 'a b'),
          GuildInvite(guild: 1, notify: true, to: ['a', 'b']),
        ]) {
          expect(
            PostInviteWebhook.fromRawRequest(
              PostInviteOperation(body: PostInviteBodyMultipart(invite))
                  .toRawRequest(base),
            ),
            PostInviteWebhook(body: invite),
          );
        }
      },
    );

    test('of no parts is an empty object', () {
      expect(PostUploadAnyWebhook.fromRawRequest(multipart([])).body, isEmpty);
      expect(
        PostUploadWebhook.fromRawRequest(
          multipart([], contentType: 'multipart/form-data; BOUNDARY="b"'),
        ).body,
        const PostUploadWebhookBody(),
      );
    });

    test('that is not multipart throws RequestBodyException', () {
      for (final raw in [
        multipart([], contentType: 'multipart/form-data'),
        request(
          headers: {'content-type': 'multipart/form-data; boundary=b'},
          body: '--b\r\nContent-Disposition: form-data; name="a"\r\n\r\nx\r\n',
        ),
        request(
          headers: {'content-type': 'multipart/form-data; boundary=b'},
          body: '--b\r\nno head\r\n--b--',
        ),
        multipart([('Content-Disposition: form-data', 'x')]),
        multipart([('Content-Type: text/plain', 'x')]),
      ]) {
        expect(
          () => PostUploadAnyWebhook.fromRawRequest(raw),
          bodyException('body is not multipart'),
        );
      }
    });

    test('a part its type does not admit throws RequestBodyException', () {
      expect(
        () => PostUploadWebhook.fromRawRequest(
          multipart([('Content-Disposition: form-data; name="count"', 'x')]),
        ),
        bodyException(r'$.count: expected an integer, got a string'),
      );
      expect(
        () => PostUploadWebhook.fromRawRequest(
          multipart([('Content-Disposition: form-data; name="owner"', '{')]),
        ),
        bodyException(r'$: not JSON'),
      );
    });
  });

  group('a body', () {
    test(
      'is read by the media type of its content-type, or else the first',
      () {
        PostBodyWebhook read(RawRequest request) =>
            PostBodyWebhook.fromRawRequest(request);
        expect(
          read(
            const PostBodyOperation(
              body: PostBodyBodyJson(Pet(id: 1, name: 'Tama')),
            ).toRawRequest(base),
          ).body,
          const Pet(id: 1, name: 'Tama'),
        );
        expect(
          read(
            const PostBodyOperation(body: PostBodyBodyText('hi'))
                .toRawRequest(base),
          ).body,
          'hi',
        );
        expect(
          read(
            request(
              headers: {'content-type': 'text/plain; charset=utf-8'},
              body: [0xFF],
            ),
          ).body,
          '\u{FFFD}',
        );
        expect(
          read(
            request(
              headers: {'content-type': 'application/xml'},
              body: '{"id": 2}',
            ),
          ).body,
          const Pet(id: 2),
        );
        expect(
          read(const PostBodyOperation().toRawRequest(base)),
          const PostBodyWebhook(),
        );
      },
    );

    test('a union is the member the discriminator names, else its default', () {
      Animal read(String body) => PostAnimalWebhook.fromRawRequest(
        request(headers: {'content-type': 'application/json'}, body: body),
      ).body;
      expect(
        read('{"kind": "cat", "name": "Tama"}'),
        const Cat(kind: 'cat', name: 'Tama'),
      );
      // A value no mapping names, and none, are defaultMapping's: Cat
      // admits the first too, and is tried first otherwise.
      expect(
        read('{"kind": "dog", "name": "Pochi"}'),
        const Stray(kind: 'dog', name: 'Pochi'),
      );
      expect(read('{"name": "Mike"}'), const Stray(name: 'Mike'));
      // Where the default does not decode it, the others do.
      expect(
        read('{"kind": "dog", "name": "Pochi", "seen": "x"}'),
        const Cat(kind: 'dog', name: 'Pochi'),
      );
    });

    test('JSON that does not parse, or is not of its type, throws', () {
      PostPetWebhook read(Object body) => PostPetWebhook.fromRawRequest(
        request(headers: {'content-type': 'application/json'}, body: body),
      );
      expect(read('{"id": 1}').body, const Pet(id: 1));
      expect(() => read('{"id":'), bodyException('body is not valid JSON'));
      expect(() => read([0xFF]), bodyException('body is not UTF-8'));
      expect(
        () => read('{"id": "1"}'),
        bodyException(r'$.id: expected an integer, got a string'),
      );
      expect(
        () => PostPetWebhook.fromRawRequest(request()),
        bodyException(r'$: expected an object, got null'),
      );
      try {
        read('[');
        fail('read');
      } on RequestBodyException catch (e) {
        expect(e.cause, isA<FormatException>());
        expect(e.request.url.path, '/hook');
        expect(
          '$e',
          'RequestBodyException (POST /hook): body is not valid JSON',
        );
      }
    });

    test('without a schema is any JSON value, and optional null', () {
      expect(
        PostJsonWebhook.fromRawRequest(
          const PostJsonOperation(body: [1, 'a']).toRawRequest(base),
        ).body,
        [1, 'a'],
      );
      expect(
        PostJsonWebhook.fromRawRequest(
          const PostJsonOperation().toRawRequest(base),
        ).body,
        isNull,
      );
    });

    test('of bytes is its bytes', () async {
      expect(
        PostBytesWebhook.fromRawRequest(
          PostBytesOperation(body: BinaryContent(Uint8List.fromList([1, 2])))
              .toRawRequest(base),
        ).body,
        [1, 2],
      );
      expect(
        PostBytesWebhook.fromRawRequest(
          await received(
            PostBytesOperation(
              body: BinaryContent.stream(Stream.value([3]), length: 1),
            ).toRawRequest(base),
          ),
        ).body,
        [3],
      );
      expect(
        PostBytesWebhook.fromRawRequest(
          const PostBytesOperation().toRawRequest(base),
        ).body,
        isNull,
      );
    });
  });

  group('a stream body', () {
    test('is its items, from the body stream or the body', () async {
      final lines = PostLinesWebhook.fromRawRequest(
        PostLinesOperation(
          body: PostLinesBodyJsonLines(
            Stream.fromIterable(const [Pet(id: 1), Pet(id: 2)]),
          ),
        ).toRawRequest(base),
      );
      expect(await lines.body!.toList(), const [Pet(id: 1), Pet(id: 2)]);
      final seq = PostLinesWebhook.fromRawRequest(
        PostLinesOperation(
          body: PostLinesBodyJsonSeq(Stream.value(const Pet(id: 3))),
        ).toRawRequest(base),
      );
      expect(await seq.body!.toList(), const [Pet(id: 3)]);
      final body = PostLinesWebhook.fromRawRequest(
        request(body: '{"id": 4}\n'),
      );
      expect(await body.body!.toList(), const [Pet(id: 4)]);
      expect(
        PostLinesWebhook.fromRawRequest(
          const PostLinesOperation().toRawRequest(base),
        ).body,
        isNull,
      );
    });

    test('ends at an item it cannot read', () async {
      final hook = PostLinesWebhook.fromRawRequest(
        request(
          headers: {'content-type': 'application/jsonl'},
          body: '{"id": 1}\n{"id": "2"}\n',
        ),
      );
      final items = <Pet>[];
      await expectLater(
        hook.body!.forEach(items.add),
        bodyException(r'$[1].id: expected an integer, got a string'),
      );
      expect(items, const [Pet(id: 1)]);
      final raw = PostRawLinesWebhook.fromRawRequest(
        request(body: '1\n"a"\nnull\n{\n'),
      );
      final values = <Object?>[];
      await expectLater(
        raw.body.forEach(values.add),
        bodyException(r'$[3]: not valid JSON'),
      );
      expect(values, [1, 'a', null]);
      await expectLater(
        PostRawLinesWebhook.fromRawRequest(request(body: [0xFF, 0x0A])).body
            .toList(),
        bodyException('body is not UTF-8'),
      );
    });
  });

  group('a response', () {
    test('is written as the operation reads it', () {
      final raw = const PostParamsWebhookResponse200(
        body: Pet(id: 1, name: 'Tama'),
        xCount: 2,
        xIds: [1, 2],
        xColor: Color(r: 1, g: 2),
        xData: Color(r: 3, g: 4),
        xNote: 'n',
      ).toRawResponse();
      expect(raw.statusCode, 200);
      expect(raw.headers, {
        'x-count': ['2'],
        'x-ids': ['1,2'],
        'x-color': ['R=1,G=2'],
        'x-data': ['{"R":3,"G":4}'],
        'x-note': ['n'],
        'content-type': ['application/json'],
      });
      final result = const PostParamsOperation(
        id: 1,
        xName: 'n',
        session: 's',
      ).decodeResponse(raw) as PostParamsResult200;
      expect(result.data, const Pet(id: 1, name: 'Tama'));
      expect(result.xCount, 2);
      expect(result.xIds, [1, 2]);
      expect(result.xColor, const Color(r: 1, g: 2));
      expect(result.xData, const Color(r: 3, g: 4));
      expect(result.xNote, 'n');
    });

    test('of a range or default takes its status code', () {
      const refused = PostParamsWebhookResponse4XX(404, body: 'nope');
      final raw = refused.toRawResponse();
      expect(raw.statusCode, 404);
      expect(raw.headers, {
        'content-type': ['text/plain'],
      });
      expect(
        (const PostParamsOperation(
          id: 1,
          xName: 'n',
          session: 's',
        ).decodeResponse(raw) as PostParamsResult4XX).data,
        'nope',
      );
      expect(
        () =>
            const PostParamsWebhookResponse4XX(500, body: 'x').toRawResponse(),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            'is not 4XX',
          ),
        ),
      );
      final otherwise = const PostParamsWebhookResponseDefault(503)
          .toRawResponse();
      expect(otherwise.statusCode, 503);
      expect(otherwise.headers, isEmpty);
      expect(otherwise.body, isEmpty);
      expect(
        const PostParamsWebhookResponse201().toRawResponse().headers,
        isEmpty,
      );
      expect(
        const PostParamsWebhookResponse201(xCount: 3).toRawResponse().headers,
        {
          'x-count': ['3'],
        },
      );
    });

    test('has == by its status and fields, and toString', () {
      expect(
        const PostParamsWebhookResponse4XX(404, body: 'a'),
        const PostParamsWebhookResponse4XX(404, body: 'a'),
      );
      expect(
        const PostParamsWebhookResponse4XX(404, body: 'a').hashCode,
        const PostParamsWebhookResponse4XX(404, body: 'a').hashCode,
      );
      expect(
        const PostParamsWebhookResponse4XX(404, body: 'a'),
        isNot(const PostParamsWebhookResponse4XX(400, body: 'a')),
      );
      expect(
        '${const PostParamsWebhookResponse4XX(404, body: 'a')}',
        'PostParamsWebhookResponse4XX(404)',
      );
      expect(
        '${const PostParamsWebhookResponse201()}',
        'PostParamsWebhookResponse201(201)',
      );
    });

    test('of each media type is sent as its own', () async {
      PostReplyResult decode(RawResponse raw) =>
          const PostReplyOperation().decodeResponse(raw);
      final json = const PostReplyWebhookResponse200(
        body: PostReplyWebhookResponse200ContentJson(Pet(id: 1)),
      ).toRawResponse();
      expect((decode(json) as PostReplyResult200).data, const Pet(id: 1));
      final text = const PostReplyWebhookResponse200(
        body: PostReplyWebhookResponse200ContentText('hi'),
      ).toRawResponse();
      expect((decode(text) as PostReplyResult200).data, 'hi');

      final image = PostReplyWebhookResponse201(
        body: BinaryContent(Uint8List.fromList([1, 2])),
        contentType: 'image/png',
      ).toRawResponse();
      expect(image.headers['content-type'], ['image/png']);
      expect((decode(image) as PostReplyResult201).data, [1, 2]);
      final streamed = PostReplyWebhookResponse201(
        body: BinaryContent.stream(Stream.value([3]), length: 1),
        contentType: 'image/png',
      ).toRawResponse();
      expect(streamed.headers['content-length'], ['1']);
      expect(await streamed.bodyStream!.toList(), [
        [3],
      ]);
      expect(
        () =>
            PostReplyWebhookResponse201(body: BinaryContent(Uint8List(0)))
                .toRawResponse(),
        throwsArgumentError,
      );

      final parts = const PostReplyWebhookResponse202(
        body: PostReplyWebhookResponse202Body(note: 'n'),
      ).toRawResponse();
      final type = parts.headers['content-type']!.single;
      expect(type, startsWith('multipart/form-data; boundary='));
      expect(
        (decode(parts) as PostReplyResult202).data,
        contains('name="note"'),
      );
      expect(
        PostUploadAnyWebhook.fromRawRequest(
          RawRequest(
            method: 'POST',
            url: base,
            headers: {'content-type': type},
            body: parts.body,
          ),
        ).body,
        {'note': 'n'},
      );

      final form = const PostReplyWebhookResponse203(body: Color(r: 1, g: 2))
          .toRawResponse();
      expect((decode(form) as PostReplyResult203).data, 'R=1&G=2');

      final lines = PostReplyWebhookResponse2XX(
        206,
        body: Stream.fromIterable([1, 'a', null]),
      ).toRawResponse();
      expect(lines.headers['content-type'], ['application/x-ndjson']);
      expect(await (decode(lines) as PostReplyResult2XX).data.toList(), [
        1,
        'a',
        null,
      ]);
      expect(
        () => PostReplyWebhookResponse2XX(
          300,
          body: Stream.value(1),
        ).toRawResponse(),
        throwsArgumentError,
      );

      final events = const PostReplyWebhookResponseDefault(
        500,
        body: 'data: hi\n\n',
      ).toRawResponse();
      expect(events.headers['content-type'], ['text/event-stream']);
      expect(await (decode(events) as PostReplyResultDefault).data.toList(), [
        ServerSentEvent('hi'),
      ]);
    });
  });

  group('a callback', () {
    test('reads the request its operation sends, and writes its response', () {
      const operation = PostEventOperation(
        xSignature: 'sig',
        body: Pet(id: 1, name: 'a'),
      );
      final hook = PostSubscribeOnEventCallback.fromRawRequest(
        operation.toRawRequest(base),
      );
      expect(
        hook,
        const PostSubscribeOnEventCallback(
          xSignature: 'sig',
          body: Pet(id: 1, name: 'a'),
        ),
      );
      expect(
        '$hook',
        r'PostSubscribeOnEventCallback(POST {$request.body#/url})',
      );
      final result = operation.decodeResponse(
        const PostSubscribeOnEventCallbackResponse200(
          body: Color(r: 1, g: 2),
          xAck: true,
        ).toRawResponse(),
      ) as PostEventResult200;
      expect(result.data, const Color(r: 1, g: 2));
      expect(result.xAck, isTrue);
      expect(
        () => PostSubscribeOnEventCallback.fromRawRequest(
          request(
            headers: {'content-type': 'application/json'},
            body: '{"id": 1}',
          ),
        ),
        parameterException('header', 'X-Signature', 'missing'),
      );
    });
  });
}
