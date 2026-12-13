import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// The parts of [request]'s multipart body, each as its name, its text and
/// its content-type.
List<(String, String, String?)> parts(RawRequest request) => [
  for (final MapEntry(:key, :value) in igataRequestMultipart(request).entries)
    for (final part in value) (key, utf8.decode(part.bytes!), part.contentType),
];

final png = BinaryContent(
  Uint8List.fromList([1, 2]),
  filename: 'a.png',
  contentType: 'image/png',
);

final body = PostUploadRequest(
  tags: const ['a b', 'c/d'],
  ids: const [1, 2],
  pipes: const ['x', 'y'],
  meta: const {'k': 'v w', 'l': 'm'},
  point: const PostUploadRequestPoint(x: 1, y: 2),
  note: '<b>&</b>',
  file: png,
  files: [png, png],
  plain: const PostUploadRequestPlain(a: 1),
);

void main() {
  test('in 3.1, a multipart/form-data field whose encoding states a style '
      'is its pairs in that style, each a part, not percent-encoded', () {
    final request = PostUploadOperation(body: body).toRawRequest(null);
    expect(
      parts(request),
      // Parts of one name are listed together, in the order they are sent.
      [
        ('tags', 'a b,c/d', null),
        ('ids', '1', null),
        ('ids', '2', null),
        ('pipes', 'x|y', null),
        ('meta[k]', 'v w', null),
        ('meta[l]', 'm', null),
        ('x', '1', null),
        ('y', '2', null),
        // Its contentType is ignored.
        ('note', '<b>&</b>', null),
        // Binary content is a file whatever the style.
        ('file', '\x01\x02', 'image/png'),
        ('files', '\x01\x02', 'image/png'),
        ('files', '\x01\x02', 'image/png'),
        ('plain', '{"a":1}', 'application/json'),
      ],
    );
  });

  test('another multipart type ignores the style', () {
    final request = const PostMixedOperation(
      body: PostMixedRequest(tags: ['a', 'b']),
    ).toRawRequest(null);
    expect(parts(request), [('tags', 'a', null), ('tags', 'b', null)]);
  });

  test('what is sent so is read back', () {
    final hook = PostUploadWebhook.fromRawRequest(
      PostUploadOperation(body: body).toRawRequest(null),
    );
    final read = hook.body;
    expect(read.tags, ['a b', 'c/d']);
    expect(read.ids, [1, 2]);
    expect(read.pipes, ['x', 'y']);
    expect(read.meta, {'k': 'v w', 'l': 'm'});
    expect(read.point, const PostUploadRequestPoint(x: 1, y: 2));
    expect(read.note, '<b>&</b>');
    expect(read.file?.bytes, [1, 2]);
    expect(read.files?.map((f) => f.filename), ['a.png', 'a.png']);
    expect(read.plain, const PostUploadRequestPlain(a: 1));
  });

  test('a part without a name is not a field', () {
    expect(
      () => PostUploadWebhook.fromRawRequest(
        RawRequest(
          method: 'POST',
          url: Uri.parse('/upload'),
          headers: const {'content-type': 'multipart/form-data; boundary=B'},
          body: Uint8List.fromList(utf8.encode('--B\r\n\r\n1\r\n--B--\r\n')),
        ),
      ),
      throwsA(
        isA<RequestBodyException>().having(
          (e) => e.message,
          'message',
          'body is not multipart',
        ),
      ),
    );
  });

  test('an exploded object takes the parts no field is named as', () {
    final request = const PostUploadOperation(
      body: PostUploadRequest(note: 'n', point: PostUploadRequestPoint(x: 3)),
    ).toRawRequest(null);
    final read = PostUploadWebhook.fromRawRequest(request).body;
    expect(read.note, 'n');
    expect(read.point, const PostUploadRequestPoint(x: 3));
  });
}
