import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:http/io_client.dart';
import 'package:test/test.dart';
import 'package:igata_adapters_fixture/client.dart';
import 'package:igata_adapters_fixture/dio_fetch.dart';
import 'package:igata_adapters_fixture/http_fetch.dart';
import 'package:igata_adapters_fixture/io_fetch.dart';

/// A request as the server received it.
typedef Received = ({
  String method,
  String path,
  Map<String, String> headers,
  List<int> body,
});

void main() {
  late HttpServer server;
  final received = <Received>[];
  // Lets /stream send the rest of its body.
  late Completer<void> next;

  setUp(() async {
    received.clear();
    next = Completer<void>();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (request.uri.path == '/stream') {
        request.response
          // A buffered response is not sent on flush.
          ..bufferOutput = false
          ..statusCode = 200
          ..headers.set('content-type', 'text/event-stream')
          ..add(utf8.encode('data: 1\n\n'));
        await request.response.flush();
        await next.future;
        request.response.add(utf8.encode('data: 2\n\n'));
        await request.response.close();
        return;
      }
      final body = [for (final chunk in await request.toList()) ...chunk];
      final headers = <String, String>{};
      request.headers.forEach((name, values) {
        headers[name] = values.join(', ');
      });
      received.add((
        method: request.method,
        path: request.uri.path,
        headers: headers,
        body: body,
      ));
      request.response
        ..statusCode = 201
        ..headers.set('x-echo', 'a')
        ..headers.add('set-cookie', 'a=1; Expires=Wed, 09 Jun 2021 10:18:14 GMT')
        ..headers.add('set-cookie', 'b=2; Path=/')
        ..add(body);
      await request.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  final adapters = <String, IgataHttpFetch Function(HttpClient client)>{
    'dart:io': ioFetch,
    'http': (client) => httpFetch(IOClient(client)),
    'dio': (client) => dioFetch(
      Dio()
        ..httpClientAdapter = IOHttpClientAdapter(
          createHttpClient: () => client,
        ),
    ),
  };

  for (final MapEntry(key: name, value: adapter) in adapters.entries) {
    group(name, () {
      Uri url(String path) =>
          Uri.parse('http://${server.address.host}:${server.port}$path');
      IgataHttpFetch fetch() => adapter(HttpClient());

      test('sends the body and returns the response', () async {
        final response = await fetch()(
          IgataRawRequest(
            method: 'PUT',
            url: url('/notes'),
            headers: {'content-type': 'text/plain', 'x-a': 'b'},
            body: Uint8List.fromList(utf8.encode('héllo')),
          ),
        );
        expect(response.statusCode, 201);
        expect(response.header('x-echo'), 'a');
        expect(utf8.decode(response.body), 'héllo');
        final request = received.single;
        expect(request.method, 'PUT');
        expect(request.path, '/notes');
        expect(request.headers['content-type'], 'text/plain');
        expect(request.headers['x-a'], 'b');
        expect(request.headers['content-length'], '6');
        expect(utf8.decode(request.body), 'héllo');
      });

      test('returns each set-cookie of several, whose dates have a comma', () async {
        final response = await fetch()(
          IgataRawRequest(method: 'GET', url: url('/session')),
        );
        expect(response.headers['set-cookie'], [
          'a=1; Expires=Wed, 09 Jun 2021 10:18:14 GMT',
          'b=2; Path=/',
        ]);
      });

      test('sends a stream of a known length with it', () async {
        final response = await fetch()(
          IgataRawRequest(
            method: 'POST',
            url: url('/blobs'),
            headers: {'content-length': '3'},
            bodyStream: Stream.fromIterable([
              [1, 2],
              [3],
            ]),
          ),
        );
        expect(response.body, [1, 2, 3]);
        final request = received.single;
        expect(request.headers['content-length'], '3');
        expect(request.headers['transfer-encoding'], isNull);
        expect(request.body, [1, 2, 3]);
      });

      test('sends a stream of an unknown length chunked', () async {
        final response = await fetch()(
          IgataRawRequest(
            method: 'POST',
            url: url('/blobs'),
            bodyStream: Stream.fromIterable([
              [1, 2],
              [3],
            ]),
          ),
        );
        expect(response.body, [1, 2, 3]);
        final request = received.single;
        expect(request.headers['content-length'], isNull);
        expect(request.headers['transfer-encoding'], 'chunked');
        expect(request.body, [1, 2, 3]);
      });

      test('returns the body as it arrives where asked', () async {
        final response = await fetch()(
          IgataRawRequest(method: 'GET', url: url('/stream'), streamResponse: true),
        );
        expect(response.statusCode, 200);
        expect(response.contentType, 'text/event-stream');
        expect(response.body, isEmpty);
        final chunks = StreamIterator(response.bodyStream!);
        final text = StringBuffer();
        // The server sends the rest only once the first event has arrived.
        while (!'$text'.endsWith('\n\n')) {
          expect(await chunks.moveNext(), isTrue);
          text.write(utf8.decode(chunks.current));
        }
        expect('$text', 'data: 1\n\n');
        next.complete();
        while (await chunks.moveNext()) {
          text.write(utf8.decode(chunks.current));
        }
        expect('$text', 'data: 1\n\ndata: 2\n\n');
      });

      test('a stream cancelled while nothing arrives leaves no connection '
          'open', () async {
        // Its one connection is the next request's too.
        final fetch = adapter(HttpClient()..maxConnectionsPerHost = 1);
        final events = StreamIterator(
          igataEvents(
            await fetch(
              IgataRawRequest(
                method: 'GET',
                url: url('/stream'),
                streamResponse: true,
              ),
            ),
          ),
        );
        expect(await events.moveNext(), isTrue);
        // It waits for another event, which the server does not send.
        final another = events.moveNext();
        await pumpEventQueue();
        await events.cancel();
        expect(await another, isFalse);
        final response = await fetch(
          IgataRawRequest(method: 'GET', url: url('/')),
        );
        expect(response.statusCode, 201);
      }, timeout: const Timeout(Duration(seconds: 10)));
    });
  }

  group('dart:io', () {
    test('a header that cannot be sent leaves no connection open', () async {
      // Its one connection is the next request's too.
      final fetch = ioFetch(HttpClient()..maxConnectionsPerHost = 1);
      final url = Uri.parse('http://${server.address.host}:${server.port}/');
      await expectLater(
        fetch(
          IgataRawRequest(
            method: 'GET',
            url: url,
            // A token read from a file, with its line feed.
            headers: {'authorization': 'Bearer t\n'},
          ),
        ),
        throwsFormatException,
      );
      final response = await fetch(IgataRawRequest(method: 'GET', url: url));
      expect(response.statusCode, 201);
    }, timeout: const Timeout(Duration(seconds: 10)));
  });

  group('dio', () {
    test('a CancelToken as the context cancels the request', () async {
      final token = CancelToken();
      final response = dioFetch(Dio())(
        IgataRawRequest(
          method: 'GET',
          url: Uri.parse('http://${server.address.host}:${server.port}/stream'),
          context: token,
        ),
      );
      token.cancel('no longer needed');
      await expectLater(
        response,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
    });

    test('another context is none of its', () async {
      final response = await dioFetch(Dio())(
        IgataRawRequest(
          method: 'PUT',
          url: Uri.parse('http://${server.address.host}:${server.port}/notes'),
          body: Uint8List.fromList([1]),
          context: const Duration(seconds: 1),
        ),
      );
      expect(response.statusCode, 201);
    });
  });
}
