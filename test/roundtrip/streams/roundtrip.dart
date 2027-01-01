import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// A response of [contentType] whose body is the UTF-8 bytes of [text], or
/// the stream of [chunks].
IgataRawResponse response(
  String contentType, {
  String? text,
  List<List<int>>? chunks,
  int statusCode = 200,
}) => IgataRawResponse(
  statusCode: statusCode,
  headers: {
    'content-type': [contentType],
  },
  body: text == null ? null : Uint8List.fromList(utf8.encode(text)),
  bodyStream: chunks == null ? null : Stream.fromIterable(chunks),
);

/// The chunks of one byte each of the UTF-8 bytes of [text].
List<List<int>> bytewise(String text) => [
  for (final byte in utf8.encode(text)) [byte],
];

/// The events of an event stream whose body is [text].
Future<List<IgataServerSentEvent>> events(String text) {
  final result = const WatchEventsOperation().decodeResponse(
    response('text/event-stream', text: text),
  );
  return (result as WatchEventsResult200).data.toList();
}

/// What a request sends as its body stream, as text.
Future<String> sent(IgataRawRequest request) async => utf8.decode([
  for (final chunk in await request.bodyStream!.toList()) ...chunk,
]);

/// Matches an [IgataResponseBodyException] whose message is [message].
Matcher bodyException(String message) => throwsA(
  isA<IgataResponseBodyException>().having(
    (e) => e.message,
    'message',
    message,
  ),
);

void main() {
  group("a request's event stream", () {
    test('sends its events as they come, as the HTML standard reads '
        'them', () async {
      final request = SendEventsOperation(
        body: Stream.fromIterable(const [
          IgataServerSentEvent('a\nb\r\nc', event: 'x', id: '1', retry: 5),
          IgataServerSentEvent(''),
        ]),
      ).toRawRequest(null);
      expect(request.headers['content-type'], 'text/event-stream');
      final text = await sent(request);
      expect(
        text,
        'event: x\nid: 1\nretry: 5\ndata: a\ndata: b\ndata: c\n\n'
        'data: \n\n',
      );
      expect(await events(text), const [
        IgataServerSentEvent('a\nb\nc', event: 'x', id: '1', retry: 5),
        IgataServerSentEvent('', id: '1'),
      ]);
    });

    test("of an itemSchema, each item's data its JSON text where it is "
        'not a string, and no data line where it has none', () async {
      final request = SendTypedEventsOperation(
        body: Stream.fromIterable(const [
          SendTypedEventsRequestItem(
            data: SendTypedEventsRequestItemData(n: 1),
            event: 'e',
          ),
          SendTypedEventsRequestItem(id: '2'),
        ]),
      ).toRawRequest(null);
      expect(await sent(request), 'event: e\ndata: {"n":1}\n\nid: 2\n\n');
    });

    test('lets go of the events once cancelled, though none comes', () async {
      var cancelled = false;
      final events = StreamController<IgataServerSentEvent>(
        onCancel: () => cancelled = true,
      );
      final request = SendEventsOperation(body: events.stream)
          .toRawRequest(null);
      final first = Completer<void>();
      final sending = request.bodyStream!.listen((_) => first.complete());
      events.add(const IgataServerSentEvent('a'));
      await first.future;
      await sending.cancel().timeout(const Duration(seconds: 5));
      expect(cancelled, isTrue);
    });

    test('ends with an error at an event or id with a line break', () {
      for (final (event, name) in const [
        (IgataServerSentEvent('', event: 'a\ndata: b'), 'event'),
        (IgataServerSentEvent('', id: '1\r2'), 'id'),
      ]) {
        final request = SendEventsOperation(
          body: Stream.fromIterable([event, const IgataServerSentEvent('c')]),
        ).toRawRequest(null);
        expect(
          request.bodyStream,
          emitsInOrder([
            emitsError(
              isA<ArgumentError>()
                  .having((e) => e.name, 'name', name)
                  .having(
                    (e) => e.message,
                    'message',
                    'a line break in an event',
                  ),
            ),
            emitsDone,
          ]),
        );
      }
    });
  });

  group('an event stream', () {
    test('is its events, as the HTML standard reads them', () async {
      expect(await events('data: a\n\ndata: b\ndata:c\n\n'), [
        IgataServerSentEvent('a'),
        IgataServerSentEvent('b\nc'),
      ]);
    });

    test('ends its lines at CRLF, LF or CR', () async {
      expect(await events('data: a\r\ndata: b\rdata: c\n\r\n'), [
        IgataServerSentEvent('a\nb\nc'),
      ]);
    });

    test('has a value up to the end of its line, colons and all, or an empty '
        'one', () async {
      expect(await events('data: {"a": "b:c"}\n\ndata:\ndata: x\n\n'), [
        IgataServerSentEvent('{"a": "b:c"}'),
        IgataServerSentEvent('\nx'),
      ]);
    });

    test('drops one space after the colon, a leading byte order mark, comments and other fields', () async {
      expect(
        await events('\u{FEFF}data:  two\n: a comment\nfoo: bar\ndata\n\n'),
        [IgataServerSentEvent(' two\n')],
      );
    });

    test(
      'gives an event its type, the last event ID and its reconnection time',
      () async {
        expect(
          await events(
            'event: add\nid: 1\nretry: 1000\ndata: a\n\n'
            'data: b\n\n'
            'id\ndata: c\n\n'
            'id: 2\u0000\nretry: 1x\nevent:\ndata: d\n\n'
            'retry: 7\nretry: 99999999999999999999\ndata: e\n\n'
            'retry: -1\ndata: f\n\n',
          ),
          [
            IgataServerSentEvent('a', event: 'add', id: '1', retry: 1000),
            IgataServerSentEvent('b', id: '1'),
            IgataServerSentEvent('c'),
            IgataServerSentEvent('d'),
            IgataServerSentEvent('e', retry: 7),
            IgataServerSentEvent('f'),
          ],
        );
      },
    );

    test('has no event without data, nor one the body ends in', () async {
      expect(await events('event: a\nid: 3\nretry: 5\n\ndata: b\n\ndata: c'), [
        IgataServerSentEvent('b', id: '3'),
      ]);
    });

    test('replaces malformed UTF-8', () async {
      final result = const WatchEventsOperation().decodeResponse(
        IgataRawResponse(
          statusCode: 200,
          body: Uint8List.fromList([...utf8.encode('data: '), 0xFF, 10, 10]),
        ),
      );
      expect(await (result as WatchEventsResult200).data.toList(), [
        IgataServerSentEvent('�'),
      ]);
    });

    test('is read from a stream split anywhere', () async {
      final result = const WatchEventsOperation().decodeResponse(
        response(
          'text/event-stream',
          chunks: bytewise('data: é\r\n\r\ndata: x\n\n'),
        ),
      );
      expect(await (result as WatchEventsResult200).data.toList(), [
        IgataServerSentEvent('é'),
        IgataServerSentEvent('x'),
      ]);
    });

    test('gives each event once it has arrived', () async {
      final body = StreamController<List<int>>();
      final result = const WatchEventsOperation().decodeResponse(
        IgataRawResponse(statusCode: 200, bodyStream: body.stream),
      );
      final events = StreamIterator((result as WatchEventsResult200).data);
      expect(body.hasListener, isFalse);
      body.add(utf8.encode('data: a\n\ndata: '));
      expect(await events.moveNext(), isTrue);
      expect(events.current, IgataServerSentEvent('a'));
      body.add(utf8.encode('b\n\n'));
      unawaited(body.close());
      expect(await events.moveNext(), isTrue);
      expect(events.current, IgataServerSentEvent('b'));
      expect(await events.moveNext(), isFalse);
    });

    test('with an itemSchema is read as its type, from its object', () async {
      final result = const WatchTypedEventsOperation().decodeResponse(
        response(
          'text/event-stream',
          text: 'event: add\nid: 7\nretry: 10\ndata: a\n\ndata: b\n\n',
        ),
      );
      final items = <WatchTypedEventsResponse200Item>[];
      await expectLater(
        (result as WatchTypedEventsResult200).data.forEach(items.add),
        bodyException(r'$[1]: missing required key event'),
      );
      final item = items.single;
      expect(item.data, 'a');
      expect(item.event, 'add');
      expect(item.id, '7');
      expect(item.retry, 10);
    });
  });

  test('a server-sent event is a value', () {
    final event = IgataServerSentEvent('a', event: 'add', id: '1', retry: 5);
    final same = IgataServerSentEvent('a', event: 'add', id: '1', retry: 5);
    expect(event, same);
    expect(event.hashCode, same.hashCode);
    for (final other in [
      IgataServerSentEvent('b', event: 'add', id: '1', retry: 5),
      IgataServerSentEvent('a', id: '1', retry: 5),
      IgataServerSentEvent('a', event: 'add', retry: 5),
      IgataServerSentEvent('a', event: 'add', id: '1'),
    ]) {
      expect(event, isNot(other));
    }
    expect(event, isNot('a'));
    expect(event.toJson(), {
      'data': 'a',
      'event': 'add',
      'id': '1',
      'retry': 5,
    });
    expect(IgataServerSentEvent('a').toJson(), {'data': 'a'});
    expect(
      '$event',
      'IgataServerSentEvent({"data":"a","event":"add","id":"1","retry":5})',
    );
  });

  group('JSON Lines', () {
    test('are a value per line, of the itemSchema\'s type', () async {
      final result = const ListItemsOperation().decodeResponse(
        response(
          'application/jsonl',
          text: '{"id": 1}\r\n\n  \n{"id": 2, "name": "b"}',
        ),
      );
      expect(await (result as ListItemsResult200).data.toList(), [
        Item(id: 1),
        Item(id: 2, name: 'b'),
      ]);
    });

    test('are values of any type without an itemSchema', () async {
      final result = const ListItemsOperation().decodeResponse(
        response(
          'application/x-ndjson',
          statusCode: 201,
          chunks: bytewise('1\n"é"\nnull\n[true]\n{"a": {}}\n'),
        ),
      );
      expect(await (result as ListItemsResult201).data.toList(), [
        1,
        'é',
        null,
        [true],
        {'a': <String, Object?>{}},
      ]);
    });

    test('end at an item that is not of its type or not JSON', () async {
      Future<List<Item>> read(String text, String message) async {
        final result = const ListItemsOperation().decodeResponse(
          response('application/jsonl', text: text),
        );
        final items = <Item>[];
        await expectLater(
          (result as ListItemsResult200).data.forEach(items.add),
          bodyException(message),
        );
        return items;
      }

      expect(
        await read(
          '{"id": 1}\n{"id": "2"}\n{"id": 3}\n',
          r'$[1].id: expected an integer, got a string',
        ),
        [Item(id: 1)],
      );
      expect(await read('{"id": 1}\n\n{"id": \n', r'$[1]: not valid JSON'), [
        Item(id: 1),
      ]);
    });

    test('end where the body is not UTF-8', () async {
      final result = const ListItemsOperation().decodeResponse(
        IgataRawResponse(
          statusCode: 201,
          bodyStream: Stream.fromIterable([
            [0x31, 0x0A],
            [0xFF, 0x0A],
          ]),
        ),
      );
      final items = <Object?>[];
      await expectLater(
        (result as ListItemsResult201).data.forEach(items.add),
        bodyException('body is not UTF-8'),
      );
      expect(items, [1]);
    });
  });

  test(
    'a stream cancelled while no item arrives lets go of its body',
    () async {
      Future<void> check(
        String first,
        Stream<Object?> Function(IgataRawResponse response) read,
      ) async {
        final body = StreamController<List<int>>();
        final items = StreamIterator(
          read(IgataRawResponse(statusCode: 200, bodyStream: body.stream)),
        );
        body.add(utf8.encode(first));
        expect(await items.moveNext(), isTrue);
        // It waits for the next item, which does not come.
        unawaited(items.moveNext());
        await pumpEventQueue();
        expect(body.hasListener, isTrue);
        await items.cancel().timeout(const Duration(seconds: 5));
        expect(body.hasListener, isFalse);
      }

      await check('data: a\n\n', (response) {
        final result = const WatchEventsOperation().decodeResponse(response);
        return (result as WatchEventsResult200).data;
      });
      await check('{"id": 1}\n', (response) {
        final result = const ListItemsOperation().decodeResponse(response);
        return (result as ListItemsResult200).data;
      });
    },
  );

  test('a JSON text sequence is a value after each record separator', () async {
    final result = const ListItemsOperation().decodeResponse(
      response(
        'application/json-seq',
        statusCode: 202,
        chunks: bytewise('\u001E{"id": 1}\n\u001E \n\u001E{"id": 2}\n'),
      ),
    );
    expect(await (result as ListItemsResult202).data.toList(), [
      Item(id: 1),
      Item(id: 2),
    ]);
  });

  test('a stream is read where the response is one', () async {
    const chat = ChatOperation();
    final events = response('text/event-stream', text: 'data: a\n\n');
    expect(chat.readsStream(events), isTrue);
    final data = (chat.decodeResponse(events) as ChatResult200).data;
    expect(await (data as ChatData200Events).value.toList(), [
      IgataServerSentEvent('a'),
    ]);
    final json = response('application/json', text: '{"id": 1}');
    expect(chat.readsStream(json), isFalse);
    expect(
      (chat.decodeResponse(json) as ChatResult200).data,
      ChatData200Json(Item(id: 1)),
    );
    expect(chat.readsStream(IgataRawResponse(statusCode: 200)), isFalse);
    expect(
      chat.readsStream(response('text/event-stream', statusCode: 400)),
      isFalse,
    );
    expect(
      chat.readsStream(response('text/event-stream', statusCode: 500)),
      isFalse,
    );
    const log = GetLogOperation();
    expect(log.readsStream(IgataRawResponse(statusCode: 200)), isTrue);
    expect(log.readsStream(response('text/plain', text: 'a')), isFalse);
    const watch = WatchEventsOperation();
    expect(watch.readsStream(IgataRawResponse(statusCode: 200)), isTrue);
    expect(watch.readsStream(IgataRawResponse(statusCode: 204)), isFalse);
    expect(watch.readsStream(IgataRawResponse(statusCode: 500)), isFalse);
    const list = ListItemsOperation();
    for (final status in [200, 201, 202]) {
      expect(list.readsStream(IgataRawResponse(statusCode: status)), isTrue);
    }
    expect(list.readsStream(IgataRawResponse(statusCode: 404)), isFalse);
    const tail = TailItemsOperation();
    expect(tail.readsStream(IgataRawResponse(statusCode: 200)), isFalse);
    expect(tail.readsStream(IgataRawResponse(statusCode: 201)), isTrue);
    expect(tail.readsStream(IgataRawResponse(statusCode: 204)), isFalse);
    expect(tail.readsStream(IgataRawResponse(statusCode: 205)), isFalse);
    expect(tail.readsStream(IgataRawResponse(statusCode: 404)), isFalse);
    expect(tail.readsStream(IgataRawResponse(statusCode: 503)), isFalse);
    expect(
      tail.decodeResponse(IgataRawResponse(statusCode: 204)),
      isA<TailItemsResultUnexpected>(),
    );
    expect(
      await (tail.decodeResponse(
        response('application/jsonl', text: '{"id": 1}\n', statusCode: 201),
      ) as TailItemsResult2XX).data.toList(),
      [Item(id: 1)],
    );
    expect(
      (tail.decodeResponse(
        response('application/json', text: '{}', statusCode: 503),
      ) as TailItemsResult5XX).data,
      Problem(),
    );
    expect(
      AddItemsOperation(body: const Stream.empty())
          .readsStream(IgataRawResponse(statusCode: 204)),
      isFalse,
    );
  });

  group('a client', () {
    test('asks for a stream where an operation reads one', () {
      final request = const WatchEventsOperation().toRawRequest(null);
      expect(request.streamResponse, isTrue);
      expect(request.copyWith().streamResponse, isTrue);
      expect(request.copyWith(streamResponse: false).streamResponse, isFalse);
      expect(const ChatOperation().toRawRequest(null).streamResponse, isTrue);
      expect(
        AddItemsOperation(body: const Stream.empty())
            .toRawRequest(null)
            .streamResponse,
        isFalse,
      );
    });

    test('reads a stream when it is listened to', () async {
      final body = StreamController<List<int>>();
      final requests = <IgataRawRequest>[];
      final api = ApiClient(
        fetch: (request) async {
          requests.add(request);
          return IgataRawResponse(
            statusCode: 200,
            headers: {
              'content-type': ['text/event-stream'],
            },
            bodyStream: body.stream,
          );
        },
      );
      final result = await api.watchEvents();
      expect(requests.single.streamResponse, isTrue);
      expect(body.hasListener, isFalse);
      body.add(utf8.encode('data: a\n\n'));
      unawaited(body.close());
      expect(await (result as WatchEventsResult200).data.toList(), [
        IgataServerSentEvent('a'),
      ]);
    });

    test(
      'reads a stream whole where the operation does not read one',
      () async {
        IgataRawResponse problem() => IgataRawResponse(
          statusCode: 400,
          headers: {
            'content-type': ['application/json'],
          },
          bodyStream: Stream.fromIterable([
            utf8.encode('{"message": '),
            utf8.encode('"no"}'),
          ]),
        );
        final api = ApiClient(fetch: (request) async => problem());
        final result = await api.chat();
        expect((result as ChatResult4XX).data, Problem(message: 'no'));
        expect(result.response.body, utf8.encode('{"message": "no"}'));
        expect(result.response.bodyStream, isNull);
        final fake = ApiClient.fake((operation) => problem());
        expect(
          ((await fake.chat()) as ChatResult4XX).data,
          Problem(message: 'no'),
        );
      },
    );

    test('reads a body that is not a stream as one', () async {
      final api = ApiClient(
        fetch: (request) async =>
            response('text/event-stream', text: 'data: a\n\n'),
      );
      final result = await api.watchEvents();
      expect(await (result as WatchEventsResult200).data.toList(), [
        IgataServerSentEvent('a'),
      ]);
      final fake = ApiClient.fake(
        (operation) =>
            response('text/event-stream', chunks: bytewise('data: b\n\n')),
      );
      final faked = await fake.watchEvents();
      expect(await (faked as WatchEventsResult200).data.toList(), [
        IgataServerSentEvent('b'),
      ]);
    });

    test('a response with a body stream', () {
      final response = IgataRawResponse(
        statusCode: 200,
        bodyStream: Stream.value([1]),
      );
      expect(response.body, isEmpty);
      expect('$response', 'IgataRawResponse(200, stream)');
      expect(
        '${IgataRawResponse(statusCode: 200)}',
        'IgataRawResponse(200, 0 bytes)',
      );
    });
  });

  group('a JSON sequence body', () {
    test('is its items as JSON Lines', () async {
      final request = AddItemsOperation(
        body: Stream.fromIterable([Item(id: 1), Item(id: 2, name: 'b')]),
      ).toRawRequest(null);
      expect(request.headers['content-type'], 'application/x-ndjson');
      expect(request.headers['content-length'], isNull);
      expect(request.body, isNull);
      expect(await sent(request), '{"id":1}\n{"id":2,"name":"b"}\n');
    });

    test('or as a JSON text sequence', () async {
      final request = PutItemsOperation(
        body: Stream<Object?>.fromIterable([
          1,
          'a',
          null,
          {
            'b': [true],
          },
        ]),
      ).toRawRequest(null);
      expect(request.headers['content-type'], 'application/json-seq');
      expect(
        await sent(request),
        '\u001E1\n\u001E"a"\n\u001Enull\n\u001E{"b":[true]}\n',
      );
    });

    test('of a variant is sent as its media type', () async {
      final lines = AddBatchOperation(
        body: AddBatchBodyJsonLines(Stream.fromIterable([Item(id: 1)])),
      ).toRawRequest(null);
      expect(lines.headers['content-type'], 'application/jsonl');
      expect(await sent(lines), '{"id":1}\n');
      final json = AddBatchOperation(body: AddBatchBodyJson([Item(id: 1)]))
          .toRawRequest(null);
      expect(utf8.decode(json.body!), '[{"id":1}]');
      expect(json.bodyStream, isNull);
    });

    test('is equal where the stream is the same', () {
      final items = Stream.fromIterable([Item(id: 1)]);
      expect(AddItemsOperation(body: items), AddItemsOperation(body: items));
      expect(
        AddItemsOperation(body: items).hashCode,
        AddItemsOperation(body: items).hashCode,
      );
      expect(
        AddItemsOperation(body: items),
        isNot(AddItemsOperation(body: Stream.fromIterable([Item(id: 1)]))),
      );
    });
  });

  test('a union decodes a stream or bytes as the variant of its type', () {
    final items = Stream.fromIterable([Item(id: 1)]);
    final lines = AddBatchBody.fromJson(items);
    expect(
      lines,
      isA<AddBatchBodyJsonLines>().having((v) => v.value, 'value', same(items)),
    );
    expect(lines.toJson(), same(items));
    final bytes = IgataBinaryContent(Uint8List.fromList([1]));
    expect(
      AddBatchBody.fromJson(bytes),
      isA<AddBatchBodyBytes>().having((v) => v.value, 'value', same(bytes)),
    );
    expect(
      AddBatchBody.fromJson([
        {'id': 1},
      ]),
      isA<AddBatchBodyJson>().having((v) => v.value, 'value', [Item(id: 1)]),
    );
  });
}
