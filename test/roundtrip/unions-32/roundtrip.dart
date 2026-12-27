import 'dart:convert';

import 'package:test/test.dart';

import 'api.dart';

/// The event [json] decodes to.
Event decode(String json) => Event.fromJson(jsonDecode(json));

/// Why decoding [json] fails: where, and what is expected there.
String failure(String json) {
  try {
    decode(json);
  } on FormatException catch (e) {
    return e.message;
  }
  fail('$json decoded');
}

void main() {
  test('a value the mapping has is the member it names', () {
    expect(
      decode('{"type": "push", "commits": 2}'),
      const PushEvent(type: 'push', commits: 2),
    );
  });

  test('a value it does not have is the member defaultMapping names', () {
    expect(
      decode('{"type": "fork", "id": 1}'),
      const OtherEvent(type: 'fork', id: 1),
    );
    // It is tried first: the others would decode this one too.
    expect(
      decode('{"type": "fork", "id": 1, "commits": 2}'),
      const OtherEvent(type: 'fork', id: 1),
    );
  });

  test('so is an object without the property', () {
    expect(decode('{"id": 1}'), const OtherEvent(id: 1));
  });

  test('the others are tried where that member fails', () {
    expect(
      decode('{"type": "fork", "tag": "v1"}'),
      const ReleaseEvent(type: 'fork', tag: 'v1'),
    );
  });

  test('where none decodes it, it fails as the member tried first does', () {
    expect(
      failure('{"type": "push", "commits": "2"}'),
      r'$.commits: expected an integer, got a string',
    );
    expect(
      failure('{"type": "fork", "commits": "2"}'),
      r'$: missing required key id',
    );
    expect(failure('{"id": "1"}'), r'$.id: expected an integer, got a string');
  });

  test('or as the class of that member whose keys the object has', () {
    // `defaultMapping` names a member met with each member of another union.
    expect(
      () =>
          Signed.fromJson(jsonDecode('{"type": "fork", "id": 1, "code": "x"}')),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          r'$.code: expected an integer, got a string',
        ),
      ),
    );
  });
}
