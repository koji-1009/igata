import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// What [request] sends as its body, its boundary `B`, each byte a
/// character.
Future<String> sent(IgataRawRequest request) async {
  final boundary = RegExp('boundary=(.*)')
      .firstMatch(request.headers['content-type']!)![1]!;
  final bytes =
      request.body ??
      [for (final chunk in await request.bodyStream!.toList()) ...chunk];
  return latin1.decode(bytes).replaceAll(boundary, 'B');
}

/// A response of [contentType] (`multipart/<subtype>` with the boundary `B`
/// by default) whose body is [body], each character a byte.
IgataRawResponse multipart(
  String body, {
  String subtype = 'mixed',
  String? contentType,
  int status = 200,
}) => IgataRawResponse(
  statusCode: status,
  headers: {
    'content-type': [contentType ?? 'multipart/$subtype; boundary=B'],
  },
  body: Uint8List.fromList(latin1.encode(body)),
);

/// The same as a stream of one byte a chunk.
IgataRawResponse charwise(String body, {required String subtype}) =>
    IgataRawResponse(
      statusCode: 206,
      headers: {
        'content-type': ['multipart/$subtype; boundary=B'],
      },
      bodyStream: Stream.fromIterable([
        for (final byte in latin1.encode(body)) [byte],
      ]),
    );

/// Matches the [IgataResponseHeaderException] for [header] with [message].
Matcher headerException(String header, String message) => throwsA(
  isA<IgataResponseHeaderException>()
      .having((e) => e.header, 'header', header)
      .having((e) => e.message, 'message', message),
);

/// Matches an [ArgumentError] of [name].
Matcher argumentError(String name) =>
    throwsA(isA<ArgumentError>().having((e) => e.name, 'name', name));

void main() {
  group('the headers an Encoding Object states for parts', () {
    test('are sent with each part of their property, one value for each '
        'part of a list', () async {
      final request = UploadOperation(
        body: UploadRequest(
          files: [
            IgataBinaryContent(Uint8List.fromList([1]), filename: 'a'),
            IgataBinaryContent(Uint8List.fromList([2]), filename: 'b'),
          ],
          meta: const UploadRequestMeta(title: 't'),
        ),
        filesXChecksum: const ['c1', 'c2'],
        metaXVersion: 2,
        metaXTags: const UploadRequestMetaXTags(a: 'x'),
      ).toRawRequest(null);
      expect(
        await sent(request),
        '--B\r\n'
        'content-disposition: form-data; name="files"; filename="a"\r\n'
        'content-type: application/octet-stream\r\n'
        'X-Checksum: c1\r\n'
        '\r\n'
        '\x01\r\n'
        '--B\r\n'
        'content-disposition: form-data; name="files"; filename="b"\r\n'
        'content-type: application/octet-stream\r\n'
        'X-Checksum: c2\r\n'
        '\r\n'
        '\x02\r\n'
        '--B\r\n'
        'content-disposition: form-data; name="meta"\r\n'
        'content-type: application/json\r\n'
        'X-Version: 2\r\n'
        'X-Tags: a=x\r\n'
        '\r\n'
        '{"title":"t"}\r\n'
        '--B--\r\n',
      );
    });

    test('a header a part must have and the call gives no text of throws '
        'ArgumentError', () {
      expect(
        () => UploadOperation(
          body: UploadRequest(
            files: [
              IgataBinaryContent(Uint8List(0)),
              IgataBinaryContent(Uint8List(0)),
            ],
          ),
          filesXChecksum: const ['c1'],
        ).toRawRequest(null),
        argumentError('X-Checksum'),
      );
      expect(
        () => const SendNoteOperation(
          body: SendNoteBodyMultipart(SendNoteRequest(text: 'a')),
        ).toRawRequest(null),
        argumentError('X-Lang'),
      );
    });

    test('a value with a line break throws ArgumentError', () {
      expect(
        () => UploadOperation(
          body: UploadRequest(files: [IgataBinaryContent(Uint8List(0))]),
          filesXChecksum: const ['a\r\nX-Other: b'],
        ).toRawRequest(null),
        argumentError('X-Checksum'),
      );
    });

    test('of one of several bodies are sent where that body is', () async {
      final request = const SendNoteOperation(
        body: SendNoteBodyMultipart(SendNoteRequest(text: 'a')),
        textXLang: 'en',
      ).toRawRequest(null);
      expect(
        await sent(request),
        '--B\r\n'
        'content-disposition: form-data; name="text"\r\n'
        'X-Lang: en\r\n'
        '\r\n'
        'a\r\n'
        '--B--\r\n',
      );
      expect(
        const SendNoteOperation(body: SendNoteBodyJson({}))
            .toRawRequest(null)
            .headers['content-type'],
        'application/json',
      );
    });

    test('by position, and past them one value for each part', () async {
      final request = const PutPageOperation(
        body: ['<p>', 'a', 'b'],
        part0ContentLocation: 'http://x/',
        itemsContentLocation: ['http://x/a', 'http://x/b'],
      ).toRawRequest(null);
      expect(
        await sent(request),
        '--B\r\n'
        'content-type: text/html\r\n'
        'Content-Location: http://x/\r\n'
        '\r\n'
        '<p>\r\n'
        '--B\r\n'
        'Content-Location: http://x/a\r\n'
        '\r\n'
        'a\r\n'
        '--B\r\n'
        'Content-Location: http://x/b\r\n'
        '\r\n'
        'b\r\n'
        '--B--\r\n',
      );
    });

    test("of a stream's parts are each item's", () async {
      final request = PutRangesOperation(
        body: Stream.fromIterable([
          (
            value: IgataBinaryContent(Uint8List.fromList([1])),
            contentRange: 'bytes 0-0/2',
            xPart: 1,
          ),
          (
            value: IgataBinaryContent(Uint8List.fromList([2])),
            contentRange: 'bytes 1-1/2',
            xPart: null,
          ),
        ]),
      ).toRawRequest(null);
      expect(
        await sent(request),
        '--B\r\n'
        'content-disposition: attachment; filename="blob"\r\n'
        'content-type: video/mp4\r\n'
        'Content-Range: bytes 0-0/2\r\n'
        'X-Part: 1\r\n'
        '\r\n'
        '\x01\r\n'
        '--B\r\n'
        'content-disposition: attachment; filename="blob"\r\n'
        'content-type: video/mp4\r\n'
        'Content-Range: bytes 1-1/2\r\n'
        '\r\n'
        '\x02\r\n'
        '--B--\r\n',
      );
    });

    test('Content-Disposition takes the place of the one the part has, and '
        'Content-Transfer-Encoding encodes its content', () async {
      final bytes = Uint8List.fromList([for (var i = 0; i < 60; i++) i]);
      // 57 bytes a line of 76 characters.
      final base64Text =
          '${base64.encode(bytes.sublist(0, 57))}\r\n'
          '${base64.encode(bytes.sublist(57))}';
      // Every byte but the printable ones but `=` is `=XX`, in lines of 76
      // characters with soft line breaks.
      final quoted = 'a=3Db=20=C3=A9${'x' * 61}=\r\n${'x' * 9}';
      final expected =
          '--B\r\n'
          'content-type: application/octet-stream\r\n'
          'Content-Transfer-Encoding: base64\r\n'
          'Content-Disposition: attachment; filename="r.bin"\r\n'
          '\r\n'
          '$base64Text\r\n'
          '--B\r\n'
          'content-disposition: form-data; name="text"\r\n'
          'Content-Transfer-Encoding: Quoted-Printable\r\n'
          '\r\n'
          '$quoted\r\n'
          '--B--\r\n';
      SendEncodedOperation operation(IgataBinaryContent file) =>
          SendEncodedOperation(
            body: SendEncodedRequest(file: file, text: 'a=b é${'x' * 70}'),
            fileContentTransferEncoding: 'base64',
            fileContentDisposition: 'attachment; filename="r.bin"',
            textContentTransferEncoding: 'Quoted-Printable',
          );
      expect(
        await sent(operation(IgataBinaryContent(bytes)).toRawRequest(null)),
        expected,
      );
      // A stream's bytes as they come.
      expect(
        await sent(
          operation(
            IgataBinaryContent.stream(
              Stream.fromIterable([bytes.sublist(0, 30), bytes.sublist(30)]),
            ),
          ).toRawRequest(null),
        ),
        expected,
      );
    });

    test('base64 has a line for each 57 bytes, and none after the last', () async {
      for (final (length, lines) in [
        (56, [56]),
        (57, [57]),
        (114, [57, 57]),
        (115, [57, 57, 1]),
      ]) {
        final request = SendEncodedOperation(
          body: SendEncodedRequest(file: IgataBinaryContent(Uint8List(length))),
          fileContentTransferEncoding: 'base64',
        ).toRawRequest(null);
        expect(
          (await sent(request)).split('\r\n\r\n').last,
          '${[for (final line in lines) base64.encode(Uint8List(line))].join('\r\n')}'
          '\r\n--B--\r\n',
          reason: '$length bytes',
        );
      }
    });

    test('quoted-printable has every byte but the printable ones as two hex '
        'digits, in lines of 76 characters', () async {
      final request = SendEncodedOperation(
        body: SendEncodedRequest(text: '!~\x7F\n${'x' * 150}'),
        textContentTransferEncoding: 'quoted-printable',
      ).toRawRequest(null);
      expect(
        (await sent(request)).split('\r\n\r\n').last,
        '!~=7F=0A${'x' * 67}=\r\n'
        '${'x' * 75}=\r\n'
        '${'x' * 8}\r\n'
        '--B--\r\n',
      );
    });

    test('a stream encoded so is let go of once the request is cancelled, '
        'while nothing comes', () async {
      final file = StreamController<List<int>>();
      final request = SendEncodedOperation(
        body: SendEncodedRequest(file: IgataBinaryContent.stream(file.stream)),
        fileContentTransferEncoding: 'base64',
      ).toRawRequest(null);
      final body = request.bodyStream!.listen((_) {});
      file.add([1]);
      await pumpEventQueue();
      expect(file.hasListener, isTrue);
      await body.cancel().timeout(const Duration(seconds: 5));
      expect(file.hasListener, isFalse);
    });

    test('7bit, 8bit and binary are as they are, and a stream of them as '
        'it is', () async {
      for (final encoding in ['7bit', '8bit', 'binary']) {
        final request = SendEncodedOperation(
          body: SendEncodedRequest(
            file: IgataBinaryContent.stream(Stream.value([1, 2])),
          ),
          fileContentTransferEncoding: encoding,
        ).toRawRequest(null);
        expect(
          await sent(request),
          '--B\r\n'
          'content-disposition: form-data; name="file"; filename="blob"\r\n'
          'content-type: application/octet-stream\r\n'
          'Content-Transfer-Encoding: $encoding\r\n'
          '\r\n'
          '\x01\x02\r\n'
          '--B--\r\n',
        );
      }
      // An empty content is no line.
      expect(
        await sent(
          SendEncodedOperation(
            body: SendEncodedRequest(file: IgataBinaryContent(Uint8List(0))),
            fileContentTransferEncoding: 'base64',
          ).toRawRequest(null),
        ),
        '--B\r\n'
        'content-disposition: form-data; name="file"; filename="blob"\r\n'
        'content-type: application/octet-stream\r\n'
        'Content-Transfer-Encoding: base64\r\n'
        '\r\n'
        '\r\n'
        '--B--\r\n',
      );
    });

    test('another content-transfer-encoding throws ArgumentError', () {
      expect(
        () => const SendEncodedOperation(
          body: SendEncodedRequest(text: 'a'),
          textContentTransferEncoding: 'x-gzip',
        ).toRawRequest(null),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'Content-Transfer-Encoding')
              .having(
                (e) => e.message,
                'message',
                'not a content-transfer-encoding this client writes',
              ),
        ),
      );
    });
  });

  group("the headers of a response's parts", () {
    const upload = UploadOperation(
      body: UploadRequest(files: []),
      filesXChecksum: [],
    );
    UploadResult200 uploaded(IgataRawResponse response) =>
        upload.decodeResponse(response) as UploadResult200;

    test('are getters of each part of their property', () {
      final result = uploaded(
        multipart(
          '--B\r\ncontent-disposition: form-data; name="files"\r\n'
          'x-checksum: c1\r\n\r\n\x01\r\n'
          '--B\r\ncontent-disposition: form-data; name="files"\r\n'
          'X-Checksum: c2\r\n\r\n\x02\r\n'
          '--B\r\ncontent-disposition: form-data; name="meta"\r\n'
          'X-Version: 3\r\n\r\n{}\r\n'
          '--B--\r\n',
          subtype: 'form-data',
        ),
      );
      expect(result.filesXChecksum, ['c1', 'c2']);
      expect(result.metaXVersion, 3);
    });

    test('are none where the body has no such part, or is of another media '
        'type', () {
      final empty = uploaded(multipart('--B--\r\n', subtype: 'form-data'));
      expect(empty.filesXChecksum, isEmpty);
      expect(empty.metaXVersion, isNull);
      final other = uploaded(
        IgataRawResponse(
          statusCode: 200,
          headers: {
            'content-type': ['application/json'],
          },
          body: Uint8List.fromList(utf8.encode('{}')),
        ),
      );
      expect(other.filesXChecksum, isEmpty);
      expect(other.metaXVersion, isNull);
      final withoutVersion = uploaded(
        multipart(
          '--B\r\ncontent-disposition: form-data; name="meta"\r\n\r\n{}\r\n'
          '--B--\r\n',
          subtype: 'form-data',
        ),
      );
      expect(withoutVersion.metaXVersion, isNull);
    });

    test('throw IgataResponseHeaderException where a part has not one it must '
        'have, or a text its type does not admit', () {
      final result = uploaded(
        multipart(
          '--B\r\ncontent-disposition: form-data; name="files"\r\n'
          'X-Checksum: c1\r\n\r\n\x01\r\n'
          '--B\r\ncontent-disposition: form-data; name="files"\r\n\r\n\x02\r\n'
          '--B\r\ncontent-disposition: form-data; name="meta"\r\n'
          'X-Version: a\r\n\r\n{}\r\n'
          '--B--\r\n',
          subtype: 'form-data',
        ),
      );
      expect(
        () => result.filesXChecksum,
        headerException('X-Checksum', r'missing in the part $.files[1]'),
      );
      expect(
        () => result.metaXVersion,
        headerException(
          'X-Version',
          r'$: expected an integer, got a string, in the part $.meta',
        ),
      );
    });

    test('by position, and past them of each part', () {
      PutPageResult200 page(String body) => const PutPageOperation(
        body: [],
        part0ContentLocation: '',
        itemsContentLocation: [],
      ).decodeResponse(multipart(body, subtype: 'related')) as PutPageResult200;
      final result = page(
        '--B\r\nContent-Location: http://x/\r\n\r\n<p>\r\n'
        '--B\r\nContent-Location: http://x/a\r\n\r\na\r\n'
        '--B\r\n\r\nb\r\n'
        '--B--\r\n',
      );
      expect(result.data, ['<p>', 'a', 'b']);
      expect(result.part0ContentLocation, 'http://x/');
      expect(result.itemsContentLocation, ['http://x/a', null]);
      expect(
        () => page('--B\r\n\r\n<p>\r\n--B--\r\n').part0ContentLocation,
        headerException('Content-Location', r'missing in the part $[0]'),
      );
      expect(page('--B--\r\n').part0ContentLocation, isNull);
    });

    test("of a stream's are each item's", () async {
      const body =
          '--B\r\ncontent-type: video/mp4\r\ncontent-range: bytes 0-0/2\r\n'
          'X-Part: 1\r\n\r\n\x01\r\n'
          '--B\r\nContent-Range: bytes 1-1/2\r\n\r\n\x02\r\n'
          '--B--\r\n';
      final result = const GetRangesOperation().decodeResponse(
        charwise(body, subtype: 'byteranges'),
      ) as GetRangesResult206;
      final items = await result.data.toList();
      expect(items.map((i) => (i.contentRange, i.xPart)), [
        ('bytes 0-0/2', 1),
        ('bytes 1-1/2', null),
      ]);
      expect(items.map((i) => i.value), [
        Uint8List.fromList([1]),
        Uint8List.fromList([2]),
      ]);
    });

    test(
      "of a stream's end it with IgataResponseHeaderException where an item "
      'has not one it must have, or a text its type does not admit',
      () async {
        Stream<Object?> ranges(String body) =>
            (const GetRangesOperation().decodeResponse(
              charwise(body, subtype: 'byteranges'),
            ) as GetRangesResult206).data;
        await expectLater(
          ranges('--B\r\n\r\n\x01\r\n--B--\r\n'),
          emitsError(
            isA<IgataResponseHeaderException>().having(
              (e) => e.message,
              'message',
              r'missing in the part $[0]',
            ),
          ),
        );
        await expectLater(
          ranges(
            '--B\r\nContent-Range: r\r\nX-Part: a\r\n\r\n\x01\r\n--B--\r\n',
          ),
          emitsError(
            isA<IgataResponseHeaderException>().having(
              (e) => e.message,
              'message',
              r'$: expected an integer, got a string, in the part $[0]',
            ),
          ),
        );
      },
    );
  });
}
