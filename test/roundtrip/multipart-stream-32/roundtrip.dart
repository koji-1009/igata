import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// A response of `multipart/<subtype>` (with the boundary `B`, unless
/// [contentType] is given) whose body arrives as [chunks], each byte of
/// theirs a character.
IgataRawResponse multipart(
  List<String> chunks, {
  String subtype = 'mixed',
  String? contentType,
}) => IgataRawResponse(
  statusCode: 200,
  headers: {
    'content-type': [contentType ?? 'multipart/$subtype; boundary=B'],
  },
  bodyStream: Stream.fromIterable([for (final c in chunks) latin1.encode(c)]),
);

/// The chunks of one character each of [text].
List<String> charwise(String text) => text.split('');

/// A part whose body is [body], of [type] where it is given.
String part(String body, {String? type}) => [
  '--B\r\n',
  if (type != null) 'content-type: $type\r\n',
  '\r\n',
  body,
  '\r\n',
].join();

/// The items of [response], read as `GET /images` reads them.
Future<List<GetImagesResponse200Item>> images(IgataRawResponse response) {
  final result = const GetImagesOperation().decodeResponse(response);
  return (result as GetImagesResult200).data.toList();
}

/// Matches an [IgataResponseBodyException] whose message is [message].
Matcher bodyException(String message) => throwsA(
  isA<IgataResponseBodyException>().having(
    (e) => e.message,
    'message',
    message,
  ),
);

/// What [request] sends as its body, its boundary `B`, each byte a
/// character.
Future<String> sent(IgataRawRequest request) async {
  final boundary = RegExp('boundary=(.*)')
      .firstMatch(request.headers['content-type']!)![1]!;
  return latin1
      .decode([
        for (final chunk in await request.bodyStream!.toList()) ...chunk,
      ])
      .replaceAll(boundary, 'B');
}

void main() {
  group('a multipart response with an itemSchema (3.2)', () {
    test('is a stream of its parts as they arrive, each read by its '
        'type', () async {
      const body =
          'preamble\r\n'
          '--B\r\ncontent-type: application/json\r\n\r\n{"id":1}\r\n'
          '--B\r\ncontent-type: application/json\r\n\r\n'
          '{"id":2,"tags":["a"]}\r\n'
          '--B--\r\nepilogue';
      const items = [
        GetImagesResponse200Item(id: 1),
        GetImagesResponse200Item(id: 2, tags: ['a']),
      ];
      expect(await images(multipart([body])), items);
      expect(await images(multipart(charwise(body))), items);
      expect(
        const GetImagesOperation().readsStream(multipart(const [])),
        isTrue,
      );
    });

    test('white space after a delimiter is not of the part', () async {
      // RFC 2046's transport padding.
      const body = '--B \t\r\n\r\n{"id":1}\r\n--B-- \r\n';
      const items = [GetImagesResponse200Item(id: 1)];
      expect(await images(multipart([body])), items);
      expect(await images(multipart(charwise(body))), items);
    });

    test('of a closing delimiter only has no items', () async {
      expect(await images(multipart(['--B--'])), isEmpty);
      expect(await images(multipart(charwise('--B--\r\n'))), isEmpty);
    });

    test('a part of many chunks is read once, not again at each', () async {
      // 8 MB in chunks of 1 KB: read again at each, they take minutes.
      final chunk = latin1.encode('a' * 1024);
      final response = IgataRawResponse(
        statusCode: 200,
        headers: {
          'content-type': ['multipart/related; boundary=B'],
        },
        bodyStream: Stream.fromIterable([
          latin1.encode('--B\r\ncontent-type: text/plain\r\n\r\n'),
          for (var i = 0; i < 8192; i++) chunk,
          latin1.encode('\r\n--B--'),
          // Each an event of its own, so that the test can time out.
        ]).asyncMap((chunk) => Future(() => chunk)),
      );
      final result = const GetFilesOperation().decodeResponse(response);
      final items = await (result as GetFilesResult200).data.toList();
      expect(
        (items.single as GetFilesResponse200ItemString).value.length,
        8192 * 1024,
      );
    });

    test('empty is no items', () async {
      expect(await images(multipart(const [])), isEmpty);
      expect(await images(multipart(const ['', ''])), isEmpty);
      expect(
        await images(multipart(const [''], contentType: 'multipart/mixed')),
        isEmpty,
      );
    });

    test('ends with an exception where it cannot be read', () async {
      await expectLater(
        images(multipart(['${part('{"id":1}')}--B'])),
        bodyException('a multipart body without its closing delimiter'),
      );
      await expectLater(
        images(multipart([part('{"id":1}')], contentType: 'multipart/mixed')),
        bodyException('a multipart body without a boundary'),
      );
      await expectLater(
        images(multipart(['${part('{"id":1}')}${part('x')}--B--'])),
        bodyException(r'$[1]: not valid JSON'),
      );
      await expectLater(
        images(multipart(['${part('{"id":"a"}')}--B--'])),
        bodyException(r'$[0].id: expected an integer, got a string'),
      );
    });

    test('lets go of the body once cancelled, though no part arrives, and '
        'without a boundary', () async {
      var released = false;
      final body = StreamController<List<int>>(onCancel: () => released = true);
      final result = const GetImagesOperation().decodeResponse(
        IgataRawResponse(
          statusCode: 200,
          headers: {
            'content-type': ['multipart/mixed; boundary=B'],
          },
          bodyStream: body.stream,
        ),
      );
      final items = StreamIterator((result as GetImagesResult200).data);
      body.add(latin1.encode('${part('{"id":1}')}--B'));
      expect(await items.moveNext(), isTrue);
      // It waits for the next part, which does not come.
      unawaited(items.moveNext());
      await pumpEventQueue();
      expect(released, isFalse);
      await items.cancel().timeout(const Duration(seconds: 5));
      expect(released, isTrue);

      released = false;
      final unnamed = StreamController<List<int>>(
        onCancel: () => released = true,
      )..add(latin1.encode(part('{"id":1}')));
      await expectLater(
        images(
          IgataRawResponse(
            statusCode: 200,
            headers: {
              'content-type': ['multipart/mixed'],
            },
            bodyStream: unnamed.stream,
          ),
        ),
        bodyException('a multipart body without a boundary'),
      );
      expect(released, isTrue);
    });

    test('a part that may be bytes or text is read by its media '
        'type', () async {
      final result = const GetFilesOperation().decodeResponse(
        multipart([
          '${part('\x01', type: 'image/png')}${part('a', type: 'text/plain')}'
              '--B--',
        ], subtype: 'related'),
      );
      final items = await (result as GetFilesResult200).data.toList();
      expect(
        (items[0] as GetFilesResponse200ItemBytes).value,
        Uint8List.fromList([1]),
      );
      expect(items[1], const GetFilesResponse200ItemString('a'));
    });
  });

  group('a multipart request with an itemSchema (3.2)', () {
    test('sends its items as they come, one part each, of the media type '
        'its prefixEncoding or itemEncoding names', () async {
      final request = PostImagesOperation(
        body: Stream.fromIterable([
          IgataBinaryContent(Uint8List.fromList([1]), filename: 'a.jpg'),
          IgataBinaryContent.stream(
            Stream.fromIterable([
              [2],
              [3],
            ]),
            filename: 'b.png',
          ),
        ]),
      ).toRawRequest(null);
      expect(request.headers['content-type'], startsWith('multipart/mixed; '));
      expect(
        await sent(request),
        '--B\r\n'
        'content-disposition: attachment; filename="a.jpg"\r\n'
        'content-type: image/jpeg\r\n'
        '\r\n'
        '\x01\r\n'
        '--B\r\n'
        'content-disposition: attachment; filename="b.png"\r\n'
        'content-type: image/png\r\n'
        '\r\n'
        '\x02\x03\r\n'
        '--B--\r\n',
      );
    });

    test('lets go of its items once cancelled, though no item comes', () async {
      final notes = StreamController<String>();
      final request = PostNotesOperation(body: notes.stream).toRawRequest(null);
      final body = request.bodyStream!.listen((_) {});
      notes.add('a');
      await pumpEventQueue();
      expect(notes.hasListener, isTrue);
      await body.cancel().timeout(const Duration(seconds: 5));
      expect(notes.hasListener, isFalse);
    });

    test('of multipart/form-data, each named as its prefixEncoding or '
        'itemEncoding states', () async {
      final request = PostNotesOperation(
        body: Stream.fromIterable(['a', 'b', 'c']),
      ).toRawRequest(null);
      expect(
        await sent(request),
        '--B\r\ncontent-disposition: form-data; name="title"\r\n\r\na\r\n'
        '--B\r\ncontent-disposition: form-data; name="note"\r\n\r\nb\r\n'
        '--B\r\ncontent-disposition: form-data; name="note"\r\n\r\nc\r\n'
        '--B--\r\n',
      );
      expect(
        await sent(
          PostNotesOperation(body: Stream.fromIterable([])).toRawRequest(null),
        ),
        '--B--\r\n',
      );
    });
  });
}
