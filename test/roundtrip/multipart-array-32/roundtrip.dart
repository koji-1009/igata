import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

final png = IgataBinaryContent(Uint8List.fromList([1, 2]), filename: 'a.png');

/// [request]'s body as text, its boundary `B`.
String text(IgataRawRequest request) {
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

  test('a multipart/form-data body that is an array names each part as the '
      'Content-Disposition header of its Encoding Object states', () {
    final request = PostFormTupleOperation(
      body: PostFormTupleRequest(png, 'hi', 3),
    ).toRawRequest(null);
    expect(
      request.headers['content-type'],
      startsWith('multipart/form-data; '),
    );
    expect(
      text(request),
      '--B\r\n'
      'content-disposition: form-data; name="image"; filename="a.png"\r\n'
      'content-type: image/png\r\n'
      '\r\n'
      '\x01\x02\r\n'
      '--B\r\n'
      'content-disposition: form-data; name="caption"\r\n'
      '\r\n'
      'hi\r\n'
      '--B\r\n'
      'content-disposition: form-data; name="a%22b"\r\n'
      '\r\n'
      '3\r\n'
      '--B--\r\n',
    );
    final list = const PostFormListOperation(body: ['a', 'b', 'c'])
        .toRawRequest(null);
    expect(
      text(list),
      '--B\r\ncontent-disposition: form-data; name="first"\r\n\r\na\r\n'
      '--B\r\ncontent-disposition: form-data; name="tags"\r\n\r\nb\r\n'
      '--B\r\ncontent-disposition: form-data; name="tags"\r\n\r\nc\r\n'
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

  test('an item that is a file or another value is a file part, or the '
      'value', () {
    final request = PostFilesOrIdsOperation(
      body: [
        PostFilesOrIdsRequestItemBytes(png),
        const PostFilesOrIdsRequestItemInt(3),
      ],
    ).toRawRequest(null);
    expect(
      text(request),
      '--B\r\n'
      'content-disposition: attachment; filename="a.png"\r\n'
      'content-type: application/octet-stream\r\n'
      '\r\n'
      '\x01\x02\r\n'
      '--B\r\n\r\n3\r\n'
      '--B--\r\n',
    );
  });
}
