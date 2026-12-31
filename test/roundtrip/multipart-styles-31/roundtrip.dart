import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// The parts of [request]'s multipart body, each as its name, its text and
/// its content-type, parts of one name listed together.
List<(String, String, String?)> parts(IgataRawRequest request) {
  final boundary = RegExp('boundary=(.*)')
      .firstMatch(request.headers['content-type']!)![1]!;
  final text = utf8.decode(request.body!);
  final byName = <String, List<(String, String, String?)>>{};
  for (final section in text.split('--$boundary').skip(1)) {
    if (section.startsWith('--')) break;
    final end = section.indexOf('\r\n\r\n');
    final head = section.substring(2, end);
    final name = RegExp(' name="([^"]*)"').firstMatch(head)![1]!;
    final type = RegExp('content-type: (.*)').firstMatch(head)?[1];
    (byName[name] ??= []).add((
      name,
      section.substring(end + 4, section.length - 2),
      type,
    ));
  }
  return [for (final list in byName.values) ...list];
}

final png = IgataBinaryContent(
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

  test("in 3.1, a part's header is percent-encoded where it has a schema, and "
      'the text the call passes where it has content', () {
    final request = const PostTaggedOperation(
      body: PostTaggedRequest(note: 'n'),
      noteXName: 'a b/c',
      noteXRaw: 'a b/c',
    ).toRawRequest(null);
    expect(
      utf8.decode(request.body!),
      contains('X-Name: a%20b%2Fc\r\nX-Raw: a b/c\r\n\r\nn\r\n'),
    );
  });

  test('another multipart type ignores the style', () {
    final request = const PostMixedOperation(
      body: PostMixedRequest(tags: ['a', 'b']),
    ).toRawRequest(null);
    expect(parts(request), [('tags', 'a', null), ('tags', 'b', null)]);
  });
}
