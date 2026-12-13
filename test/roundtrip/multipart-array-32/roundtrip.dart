import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

final png = BinaryContent(Uint8List.fromList([1, 2]), filename: 'a.png');

/// [request]'s body as text, its boundary `B`.
String text(RawRequest request) {
  final boundary = RegExp('boundary=(.*)')
      .firstMatch(request.headers['content-type']!)![1]!;
  return latin1.decode(request.body!).replaceAll(boundary, 'B');
}

void main() {
  test('in 3.2, a multipart body that is an array is its parts by position, '
      'each of the media type its prefixEncoding names', () {
    final request = PostTupleOperation(
      body: PostTupleRequest(const PostTupleRequestItem1(a: 1), png, '<b>', 2),
    ).toRawRequest(null);
    expect(request.headers['content-type'], startsWith('multipart/mixed; '));
    expect(
      text(request),
      '--B\r\n'
      'content-type: application/vnd.a+json\r\n'
      '\r\n'
      '{"a":1}\r\n'
      '--B\r\n'
      'content-disposition: attachment; filename="a.png"\r\n'
      'content-type: application/octet-stream\r\n'
      '\r\n'
      '\x01\x02\r\n'
      '--B\r\n'
      'content-type: text/html\r\n'
      '\r\n'
      '<b>\r\n'
      '--B\r\n'
      '\r\n'
      '2\r\n'
      '--B--\r\n',
    );
  });

  test("and past them, of the media type its itemEncoding names", () {
    final request = PostFilesOperation(body: [png, png]).toRawRequest(null);
    expect(
      text(request),
      '--B\r\n'
      'content-disposition: attachment; filename="a.png"\r\n'
      'content-type: image/png\r\n'
      '\r\n'
      '\x01\x02\r\n'
      '--B\r\n'
      'content-disposition: attachment; filename="a.png"\r\n'
      'content-type: image/png\r\n'
      '\r\n'
      '\x01\x02\r\n'
      '--B--\r\n',
    );
  });

  test('a part of no type is JSON where it is not a string, number, boolean '
      'or bytes', () {
    final request = const PostOpenOperation(
      body: [
        'a',
        1,
        null,
        {'b': true},
      ],
    ).toRawRequest(null);
    expect(
      text(request),
      '--B\r\n\r\na\r\n'
      '--B\r\n\r\n1\r\n'
      '--B\r\ncontent-type: application/json\r\n\r\nnull\r\n'
      '--B\r\ncontent-type: application/json\r\n\r\n{"b":true}\r\n'
      '--B--\r\n',
    );
  });

  test('what is sent so is read back, by position', () {
    final tuple = PostTupleWebhook.fromRawRequest(
      PostTupleOperation(
        body: PostTupleRequest(
          const PostTupleRequestItem1(a: 1),
          png,
          '<b>',
          2,
        ),
      ).toRawRequest(null),
    ).body;
    expect(tuple.item1, const PostTupleRequestItem1(a: 1));
    expect(tuple.item2.bytes, [1, 2]);
    expect(tuple.item2.filename, 'a.png');
    expect(tuple.item3, '<b>');
    expect(tuple.item4, 2);
    final files = PostFilesWebhook.fromRawRequest(
      PostFilesOperation(body: [png, png]).toRawRequest(null),
    ).body;
    expect([for (final f in files) f.contentType], ['image/png', 'image/png']);
    // Object?'s parts are read as a union's: text without a JSON type.
    final open = PostOpenWebhook.fromRawRequest(
      const PostOpenOperation(
        body: [
          'a',
          1,
          {'b': true},
        ],
      ).toRawRequest(null),
    ).body;
    expect(open, [
      'a',
      '1',
      {'b': true},
    ]);
  });

  test('a body of fewer parts than the tuple has items is not read', () {
    expect(
      () => PostTupleWebhook.fromRawRequest(
        RawRequest(
          method: 'POST',
          url: Uri.parse('/tuple'),
          headers: const {'content-type': 'multipart/mixed; boundary=B'},
          body: Uint8List.fromList(utf8.encode('--B\r\n\r\n1\r\n--B--\r\n')),
        ),
      ),
      throwsA(isA<RequestBodyException>()),
    );
  });
}
