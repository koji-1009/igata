import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// A response of [status] with [body], of [contentType] where it is given.
IgataRawResponse response(
  int status, [
  String body = '',
  String? contentType,
]) => IgataRawResponse(
  statusCode: status,
  headers: {
    if (contentType != null) 'Content-Type': [contentType],
  },
  body: Uint8List.fromList(utf8.encode(body)),
);

/// The message of the [IgataResponseBodyException] that decoding [raw] with
/// [operation] throws.
String failure(ApiSchema operation, IgataRawResponse raw) {
  try {
    operation.decodeResponse(raw);
  } on IgataResponseBodyException catch (e) {
    expect(e.response, same(raw));
    return e.message;
  }
  fail('$raw decoded');
}

/// Matches the [IgataStatusException] of [result].
Matcher statusException(IgataResult<Object?> result, int status) =>
    isA<IgataStatusException>()
        .having((e) => e.result, 'result', same(result))
        .having((e) => e.response, 'response', same(result.response))
        .having((e) => e.statusCode, 'statusCode', status);

void main() {
  test('a document without servers is served at /', () {
    expect(ApiServers.server1(), Uri.parse('/'));
    expect(
      const GetThingOperation(id: 1).toRawRequest(ApiServers.server1()).url,
      Uri.parse('/things/1'),
    );
  });

  const getThing = GetThingOperation(id: 1);
  const deleteThing = DeleteThingOperation(id: 1);
  const listThings = ListThingsOperation();
  const getReport = GetReportOperation();
  const putThing = PutThingOperation(id: 1);
  const headThing = HeadThingOperation(id: 1);

  group(
    'a status is the variant of its code, else its range, else default',
    () {
      test('a code with content', () {
        final result = getThing.decodeResponse(
          response(200, '{"id": 1, "label": "one"}', 'application/json'),
        );
        expect(
          result,
          isA<GetThingResult200>().having(
            (r) => r.data,
            'data',
            const Thing(id: 1, label: 'one'),
          ),
        );
        expect(result.status, 200);
        expect(result.response.statusCode, 200);
      });

      test('a code without content', () {
        final result = getThing.decodeResponse(response(204));
        expect(result, isA<GetThingResult204>());
      });

      test('a range', () {
        expect(
          getThing.decodeResponse(response(201, '{"id": 2}')),
          isA<GetThingResult2XX>().having(
            (r) => r.data,
            'data',
            const Thing(id: 2),
          ),
        );
        expect(
          getThing.decodeResponse(response(400, 'bad', 'text/plain')),
          isA<GetThingResult4XX>().having((r) => r.data, 'data', 'bad'),
        );
      });

      test('a code before its range', () {
        expect(
          getThing.decodeResponse(response(404, '{"title": "gone"}')),
          isA<GetThingResult404>().having(
            (r) => r.data,
            'data',
            const Problem(title: 'gone'),
          ),
        );
      });

      test('default', () {
        final result = getThing.decodeResponse(
          response(500, '{"title": "oops"}'),
        );
        expect(
          result,
          isA<GetThingResultDefault>().having(
            (r) => r.data,
            'data',
            const Problem(title: 'oops'),
          ),
        );
        final any = listThings.decodeResponse(response(200, '[{"id": 1}]'));
        expect(
          any,
          isA<ListThingsResultDefault>().having((r) => r.data, 'data', [
            {'id': 1},
          ]),
        );
      });

      test('Unexpected, without default', () {
        expect(
          deleteThing.decodeResponse(response(500)),
          isA<DeleteThingResultUnexpected>(),
        );
        expect(
          deleteThing.decodeResponse(response(200)),
          isA<DeleteThingResultUnexpected>(),
        );
      });
    },
  );

  group('a response to HEAD, a 204, a 205 and a 304 have no content', () {
    test('a HEAD response has no data, whatever the document gives it', () {
      final result = headThing.decodeResponse(response(200));
      expect(result, isA<HeadThingResult200>());
      expect(() => result.dataOrThrow, returnsNormally);
      expect(headThing.toRawRequest(null).headers, isEmpty);
    });

    test('nor has a 204 the document gives content', () {
      expect(putThing.decodeResponse(response(204)), isA<PutThingResult204>());
    });

    test('one a range or default with content would take is Unexpected', () {
      expect(
        getThing.decodeResponse(response(205)),
        isA<GetThingResultUnexpected>(),
      );
      final notModified = getThing.decodeResponse(response(304));
      expect(notModified, isA<GetThingResultUnexpected>());
      expect(
        () => notModified.dataOrThrow,
        throwsA(statusException(notModified, 304)),
      );
      expect(
        listThings.decodeResponse(response(204)),
        isA<ListThingsResultUnexpected>(),
      );
    });
  });

  group('dataOrThrow', () {
    test('is the data of a documented 2xx status', () {
      expect(
        getThing.decodeResponse(response(200, '{"id": 1}')).dataOrThrow,
        const Thing(id: 1),
      );
      expect(
        getThing.decodeResponse(response(250, '{"id": 2}')).dataOrThrow,
        const Thing(id: 2),
      );
    });

    test('is null for one without content beside one with', () {
      expect(getThing.decodeResponse(response(204)).dataOrThrow, isNull);
    });

    test('returns where none has content', () {
      final result = deleteThing.decodeResponse(response(204));
      expect(() => result.dataOrThrow, returnsNormally);
    });

    test('throws for any other status', () {
      final error = getThing.decodeResponse(response(404, '{"title": "x"}'));
      expect(() => error.dataOrThrow, throwsA(statusException(error, 404)));
      final other = getThing.decodeResponse(response(503, '{"title": "x"}'));
      expect(() => other.dataOrThrow, throwsA(statusException(other, 503)));
      final undocumented = deleteThing.decodeResponse(response(200));
      expect(
        () => undocumented.dataOrThrow,
        throwsA(statusException(undocumented, 200)),
      );
      final missing = deleteThing.decodeResponse(
        response(404, '{"title": "x"}'),
      );
      expect(() => missing.dataOrThrow, throwsA(statusException(missing, 404)));
    });

    test('throws for default, even of a 2xx status', () {
      final result = listThings.decodeResponse(response(200, '[]'));
      expect(() => result.dataOrThrow, throwsA(statusException(result, 200)));
    });

    test('throws IgataStatusException of the others', () {
      final error = getThing.decodeResponse(response(404, '{"title": "x"}'));
      expect(
        () => error.dataOrThrow,
        throwsA(isA<IgataStatusException<GetThingResultOther>>()),
      );
      final undocumented = deleteThing.decodeResponse(response(200));
      expect(
        () => undocumented.dataOrThrow,
        throwsA(isA<IgataStatusException<DeleteThingResultOther>>()),
      );
      final any = listThings.decodeResponse(response(200, '[]'));
      expect(
        () => any.dataOrThrow,
        throwsA(isA<IgataStatusException<ListThingsResultOther>>()),
      );
    });
  });

  group('dataOrNull', () {
    test('is the data of a documented 2xx status', () {
      expect(
        getThing.decodeResponse(response(200, '{"id": 1}')).dataOrNull,
        const Thing(id: 1),
      );
      expect(
        getThing.decodeResponse(response(250, '{"id": 2}')).dataOrNull,
        const Thing(id: 2),
      );
      expect(
        getReport.decodeResponse(response(200, 'id', 'text/csv')).dataOrNull,
        const GetReportData200Text('id'),
      );
    });

    test('is null for one without content, and for any other status', () {
      expect(getThing.decodeResponse(response(204)).dataOrNull, isNull);
      expect(
        getThing.decodeResponse(response(404, '{"title": "x"}')).dataOrNull,
        isNull,
      );
      expect(getThing.decodeResponse(response(304)).dataOrNull, isNull);
      expect(getReport.decodeResponse(response(500)).dataOrNull, isNull);
    });
  });

  group('when', () {
    String described(IgataRawResponse raw) => getThing
        .decodeResponse(raw)
        .when(
          on200: (thing) => '200 ${thing.id}',
          on204: () => '204',
          on2XX: (status, thing) => '2XX $status ${thing.id}',
          on404: (problem) => '404 ${problem.title}',
          on4XX: (status, text) => '4XX $status $text',
          onDefault: (status, problem) => 'default $status ${problem.title}',
          onUnexpected: (status) => 'unexpected $status',
        );

    test('calls the function of the variant, with its data, and the status '
        'of a range, default and Unexpected', () {
      expect(described(response(200, '{"id": 1}')), '200 1');
      expect(described(response(204)), '204');
      expect(described(response(201, '{"id": 2}')), '2XX 201 2');
      expect(described(response(404, '{"title": "gone"}')), '404 gone');
      expect(described(response(400, 'bad', 'text/plain')), '4XX 400 bad');
      expect(described(response(500, '{"title": "oops"}')), 'default 500 oops');
      expect(described(response(304)), 'unexpected 304');
    });

    test('of every operation, without data where it has none', () {
      String deleted(IgataRawResponse raw) => deleteThing
          .decodeResponse(raw)
          .when(
            on204: () => '204',
            on404: (problem) => '404 ${problem.title}',
            onUnexpected: (status) => 'unexpected $status',
          );
      expect(deleted(response(204)), '204');
      expect(deleted(response(404, '{"title": "x"}')), '404 x');
      expect(deleted(response(500)), 'unexpected 500');
      Object? listed(IgataRawResponse raw) => listThings
          .decodeResponse(raw)
          .when(
            onDefault: (status, data) => data,
            onUnexpected: (status) => status,
          );
      expect(listed(response(200, '[1]')), [1]);
      expect(listed(response(204)), 204);
      expect(
        headThing
            .decodeResponse(response(200))
            .when(on200: () => 200, onUnexpected: (status) => 0),
        200,
      );
    });

    test('of a result to come', () async {
      final client = ApiClient(
        fetch: (request) async => response(404, '{"title": "gone"}'),
      );
      expect(
        await client
            .getThing(id: 1)
            .when(
              on200: (thing) => '200',
              on204: () => '204',
              on2XX: (status, thing) => '2XX',
              on404: (problem) => '404 ${problem.title}',
              on4XX: (status, text) => '4XX',
              onDefault: (status, problem) => 'default',
              onUnexpected: (status) => 'unexpected',
            ),
        '404 gone',
      );
    });
  });

  group('maybeWhen', () {
    String some(IgataRawResponse raw) => getThing
        .decodeResponse(raw)
        .maybeWhen(
          on200: (thing) => '200 ${thing.id}',
          on204: () => '204',
          on4XX: (status, text) => '4XX $status $text',
          onUnexpected: (status) => 'unexpected $status',
          orElse: (result) => 'else ${result.status}',
        );

    test('calls the function of the variant where it is given', () {
      expect(some(response(200, '{"id": 1}')), '200 1');
      expect(some(response(204)), '204');
      expect(some(response(400, 'bad', 'text/plain')), '4XX 400 bad');
      expect(some(response(304)), 'unexpected 304');
    });

    test('and orElse with the result where it is not', () {
      expect(some(response(201, '{"id": 2}')), 'else 201');
      expect(some(response(404, '{"title": "gone"}')), 'else 404');
      expect(some(response(500, '{"title": "oops"}')), 'else 500');
      expect(
        deleteThing
            .decodeResponse(response(204))
            .maybeWhen(
              on404: (problem) => 'no',
              orElse: (result) => '${result.runtimeType}',
            ),
        'DeleteThingResult204',
      );
      expect(
        listThings
            .decodeResponse(response(200, '[1]'))
            .maybeWhen(orElse: (result) => result.status),
        200,
      );
    });

    test('of a result to come', () async {
      final client = ApiClient(
        fetch: (request) async => response(404, '{"title": "gone"}'),
      );
      expect(
        await client
            .getThing(id: 1)
            .maybeWhen(
              on404: (problem) => '404 ${problem.title}',
              orElse: (result) => 'else',
            ),
        '404 gone',
      );
    });
  });

  group('the others: every variant but the documented 2xx ones', () {
    test('are the non-2xx codes, ranges, default and Unexpected', () {
      expect(
        getThing.decodeResponse(response(404, '{"title": "x"}')),
        isA<GetThingResultOther>(),
      );
      expect(
        getThing.decodeResponse(response(400, 'bad', 'text/plain')),
        isA<GetThingResultOther>(),
      );
      expect(
        getThing.decodeResponse(response(500, '{"title": "x"}')),
        isA<GetThingResultOther>(),
      );
      expect(
        getThing.decodeResponse(response(304)),
        isA<GetThingResultOther>(),
      );
      expect(
        getThing.decodeResponse(response(200, '{"id": 1}')),
        isNot(isA<GetThingResultOther>()),
      );
    });

    test('include default and Unexpected of a 2xx status', () {
      expect(
        listThings.decodeResponse(response(200, '[]')),
        isA<ListThingsResultOther>(),
      );
      expect(
        deleteThing.decodeResponse(response(200)),
        isA<DeleteThingResultOther>(),
      );
    });
  });

  test('the others, and they alone, are IgataOtherResult', () {
    // Whether dataOrThrow returns, told without the operation's types.
    bool returns(IgataResult<Object?> result) => result is! IgataOtherResult;
    expect(returns(getThing.decodeResponse(response(200, '{"id": 1}'))), true);
    expect(returns(deleteThing.decodeResponse(response(204))), true);
    expect(returns(deleteThing.decodeResponse(response(200))), false);
    expect(returns(listThings.decodeResponse(response(200, '[]'))), false);
    expect(
      returns(getThing.decodeResponse(response(404, '{"title": "x"}'))),
      false,
    );
  });

  group('every result is an IgataResult', () {
    test('and one with data an IgataDataResult', () {
      final IgataDataResult<Thing?> thing = getThing.decodeResponse(
        response(200, '{"id": 1}'),
      );
      expect(thing.dataOrNull, const Thing(id: 1));
      final IgataResult<void> deleted = deleteThing.decodeResponse(
        response(204),
      );
      expect(deleted.status, 204);
      final IgataResult<Never> any = listThings.decodeResponse(response(500));
      expect(any.status, 500);
    });
  });

  group('a status of several media types reads the one of its content-type, as '
      'its variant', () {
    GetReportData200 data(IgataRawResponse raw) =>
        getReport.decodeResponse(raw).dataOrThrow;

    test('JSON', () {
      expect(
        data(response(200, '{"id": 1}', 'application/json')),
        const GetReportData200Json(Thing(id: 1)),
      );
      expect(
        data(response(200, '{"id": 1}', 'Application/JSON; charset=utf-8')),
        const GetReportData200Json(Thing(id: 1)),
      );
    });

    test('text', () {
      expect(
        data(response(200, 'id\n1', 'text/csv; charset=utf-8')),
        const GetReportData200Text('id\n1'),
      );
      expect(
        data(response(200, 'id', 'text/csv ; charset=utf-8; header=present')),
        const GetReportData200Text('id'),
      );
    });

    test('a range', () {
      expect(
        data(response(200, 'PNG', 'image/png')),
        isA<GetReportData200Bytes>().having(
          (d) => utf8.decode(d.value),
          'text',
          'PNG',
        ),
      );
    });

    test('the first where none is of its content-type, or it has none', () {
      expect(
        data(response(200, '{"id": 1}')),
        const GetReportData200Json(Thing(id: 1)),
      );
      expect(
        data(response(200, '{"id": 1}', 'application/xml')),
        const GetReportData200Json(Thing(id: 1)),
      );
      expect(
        failure(getReport, response(200, '<id/>', 'application/xml')),
        'body is not valid JSON',
      );
      // Another media type than text/csv, though its name starts so.
      expect(
        failure(getReport, response(200, 'version 1.0', 'text/csv-schema')),
        'body is not valid JSON',
      );
    });

    test('the first where it has no content-type, whatever a range holds', () {
      const getExport = GetExportOperation();
      expect(
        getExport.decodeResponse(response(200, '{"id": 1}')).dataOrThrow,
        const GetExportData200Json(Thing(id: 1)),
      );
      expect(
        getExport.decodeResponse(response(200, 'PDF', 'a/b')).dataOrThrow,
        isA<GetExportData200Bytes>(),
      );
    });

    test('Unexpected for another status', () {
      expect(
        getReport.decodeResponse(response(404, 'gone', 'text/plain')),
        isA<GetReportResultUnexpected>(),
      );
    });
  });

  group('a body its type does not admit throws IgataResponseBodyException', () {
    test('a value, with where it is', () {
      expect(
        failure(getThing, response(200, '{"label": "x"}')),
        r'$: missing required key id',
      );
      expect(
        failure(getThing, response(404, '{"title": 1}')),
        r'$.title: expected a string, got a number',
      );
      expect(
        failure(getThing, response(200)),
        r'$: expected an object, got null',
      );
    });

    test('not JSON', () {
      expect(failure(getThing, response(200, '{')), 'body is not valid JSON');
      expect(
        failure(
          getThing,
          IgataRawResponse(
            statusCode: 200,
            body: Uint8List.fromList([0x7b, 0xff]),
          ),
        ),
        'body is not UTF-8',
      );
    });

    test('but text replaces malformed UTF-8', () {
      expect(
        getThing.decodeResponse(
          IgataRawResponse(
            statusCode: 400,
            body: Uint8List.fromList([0x61, 0xff]),
          ),
        ),
        isA<GetThingResult4XX>().having((r) => r.data, 'data', 'a�'),
      );
    });
  });

  group('ApiClient', () {
    test(
      'sends the request the operation builds, and decodes its response',
      () async {
        final sent = <IgataRawRequest>[];
        final client = ApiClient(
          baseUrl: Uri.parse('https://example.com/v1/'),
          fetch: (request) async {
            sent.add(request);
            return response(200, '{"id": 7}', 'application/json');
          },
        );
        expect((await client.getThing(id: 7)).dataOrThrow, const Thing(id: 7));
        expect(sent, hasLength(1));
        expect(sent.single.method, 'GET');
        expect(sent.single.url, Uri.parse('https://example.com/v1/things/7'));
        expect(sent.single.headers, {'accept': 'application/json, text/plain'});
        expect(sent.single.body, isNull);
      },
    );

    test('sends relative URLs without a base URL', () async {
      final sent = <IgataRawRequest>[];
      final client = ApiClient(
        fetch: (request) async {
          sent.add(request);
          return response(204);
        },
      );
      expect(client.baseUrl, isNull);
      expect(await client.deleteThing(id: 3), isA<DeleteThingResult204>());
      expect(sent.single.method, 'DELETE');
      expect(sent.single.url, Uri.parse('/things/3'));
      expect(sent.single.headers, {'accept': 'application/json'});
      await client.getReport();
      expect(sent.last.url, Uri.parse('/report'));
      expect(sent.last.headers, {
        'accept': 'application/json, text/csv, image/*',
      });
    });

    test('lets IgataResponseBodyException through', () async {
      final client = ApiClient(
        fetch: (request) async => response(200, '{"id": "7"}'),
      );
      await expectLater(
        client.getThing(id: 7),
        throwsA(
          isA<IgataResponseBodyException>().having(
            (e) => e.message,
            'message',
            r'$.id: expected an integer, got a string',
          ),
        ),
      );
    });

    test('a result to come has dataOrThrow and dataOrNull', () async {
      var status = 200;
      final client = ApiClient(
        fetch: (request) async => switch (status) {
          200 => response(200, '{"id": 7}', 'application/json'),
          _ => response(status),
        },
      );
      expect(await client.getThing(id: 7).dataOrThrow, const Thing(id: 7));
      expect(await client.getThing(id: 7).dataOrNull, const Thing(id: 7));
      status = 304;
      expect(await client.getThing(id: 7).dataOrNull, isNull);
      await expectLater(
        client.getThing(id: 7).dataOrThrow,
        throwsA(isA<IgataStatusException<GetThingResultOther>>()),
      );
      status = 204;
      await expectLater(client.deleteThing(id: 7).dataOrThrow, completes);
    });
  });

  group('withHeaders, withContext, withFetch', () {
    final sent = <IgataRawRequest>[];
    final client = ApiClient(
      baseUrl: Uri.parse('https://example.com/v1?key=k'),
      fetch: (request) async {
        sent.add(request);
        return response(204);
      },
    );
    setUp(sent.clear);

    test('send nothing more where none is given', () async {
      await client.deleteThing(id: 1);
      expect(sent.single.headers, {'accept': 'application/json'});
      expect(sent.single.context, isNull);
    });

    test(
      'headers go over the operation\'s, the later over the earlier',
      () async {
        await client
            .withHeaders({'X-Trace': '1', 'Accept': 'text/plain'})
            .withHeaders({'x-trace': '2', 'x-other': 'o'})
            .deleteThing(id: 1);
        expect(sent.single.headers, {
          'accept': 'text/plain',
          'x-trace': '2',
          'x-other': 'o',
        });
      },
    );

    test('a context goes to the fetch, the later in place of the earlier, '
        'null none', () async {
      final configured = client.withContext('first').withContext('second');
      await configured.deleteThing(id: 1);
      expect(sent.last.context, 'second');
      await configured.withContext(null).deleteThing(id: 1);
      expect(sent.last.context, isNull);
      await configured.withHeaders({'x-a': 'a'}).deleteThing(id: 1);
      expect(sent.last.context, 'second');
      expect(sent.last.headers['x-a'], 'a');
      // Any value is a context, also the one every `const Object()` is.
      await configured.withContext(const Object()).deleteThing(id: 1);
      expect(sent.last.context, same(const Object()));
    });

    test('a fetch wraps the one before it, which the others keep', () async {
      final seen = <String?>[];
      final wrapped = client
          .withHeaders({'x-a': 'a'})
          .withFetch(
            (next) => (request) {
              seen.add(request.headers['x-a']);
              return next(
                request.copyWith(
                  headers: {
                    'authorization': 'Bearer default',
                    ...request.headers,
                  },
                ),
              );
            },
          )
          .withContext(1);
      await wrapped.deleteThing(id: 1);
      expect(seen, ['a']);
      expect(sent.single.headers['authorization'], 'Bearer default');
      expect(sent.single.context, 1);
      expect(
        sent.single.url,
        Uri.parse('https://example.com/v1/things/1?key=k'),
      );
      await wrapped
          .withHeaders({'authorization': 'Bearer mine'})
          .deleteThing(id: 1);
      expect(sent.last.headers['authorization'], 'Bearer mine');
    });
  });

  group('withSend', () {
    test('wraps the send, and the other with methods keep it', () async {
      final sent = <IgataRawRequest>[];
      final keys = <String>[];
      var fail = true;
      final client = ApiClient(
        baseUrl: Uri.parse('https://example.com'),
        fetch: (request) async {
          sent.add(request);
          if (fail) {
            fail = false;
            return response(200, '{');
          }
          return response(200, '{"id": 1}');
        },
      );
      // Retries a query once where its body cannot be read.
      ApiClient retrying = client.withSend((next) {
        Future<R> send<R>(IgataOperation<ApiSchema, R> operation) async {
          keys.add('$operation');
          if (operation is! IgataQueryOperation) return next(operation);
          try {
            return await next(operation);
          } on IgataResponseBodyException {
            return next(operation);
          }
        }

        return send;
      });
      retrying = retrying
          .withHeaders({'x-a': 'a'})
          .withContext('c')
          .withFetch((next) => next);
      expect(retrying.baseUrl, Uri.parse('https://example.com'));
      expect(await retrying.getThing(id: 1).dataOrThrow, const Thing(id: 1));
      expect(keys, ['GetThingOperation(GET /things/1)']);
      expect(sent, hasLength(2));
      expect(sent.last.headers['x-a'], 'a');
      expect(sent.last.context, 'c');
      expect(sent.last.url, Uri.parse('https://example.com/things/1'));
    });

    test('nests, the later outside the earlier', () async {
      final order = <String>[];
      IgataSend<ApiSchema> Function(IgataSend<ApiSchema>) named(String name) =>
          (next) {
            Future<R> send<R>(IgataOperation<ApiSchema, R> operation) {
              order.add(name);
              return next(operation);
            }

            return send;
          };
      final client = ApiClient(fetch: (request) async => response(204))
          .withSend(named('inner'))
          .withSend(named('outer'));
      await client.deleteThing(id: 1);
      expect(order, ['outer', 'inner']);
    });
  });

  test('toString says the status', () {
    expect('${response(200, '{"id": 1}')}', 'IgataRawResponse(200, 9 bytes)');
    final error = getThing.decodeResponse(response(404, '{"title": "x"}'));
    expect(
      () => error.dataOrThrow,
      throwsA(
        isA<IgataStatusException>().having(
          (e) => '$e',
          'toString',
          'IgataStatusException: status 404',
        ),
      ),
    );
    expect(
      () => getThing.decodeResponse(response(200, '{')),
      throwsA(
        isA<IgataResponseBodyException>().having(
          (e) => '$e',
          'toString',
          'IgataResponseBodyException (status 200): body is not valid JSON',
        ),
      ),
    );
  });

  group('ApiClient.fake', () {
    final fake = ApiClient.fake(
      (operation) => switch (operation) {
        GetThingOperation(:final id) => GetThingResult200(
          response(200),
          Thing(id: id),
        ),
        DeleteThingOperation() => response(404, '{"title": "gone"}'),
        PutThingOperation() || HeadThingOperation() => response(204),
        GetReportOperation() => response(200, 'id', 'text/csv'),
        GetExportOperation() => response(200, '{"id": 1}'),
        ListThingsOperation() => 'not a result',
      },
    );

    test('answers with the result the handler gives', () async {
      expect((await fake.getThing(id: 3)).dataOrThrow, const Thing(id: 3));
    });

    test('decodes the response the handler gives', () async {
      expect(
        await fake.deleteThing(id: 3),
        isA<DeleteThingResult404>().having(
          (r) => r.data,
          'data',
          const Problem(title: 'gone'),
        ),
      );
      expect(
        (await fake.getReport()).dataOrThrow,
        const GetReportData200Text('id'),
      );
    });

    test('throws StateError for any other answer', () async {
      await expectLater(
        fake.listThings(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'IgataClient.fake: the handler answered '
                'ListThingsOperation(GET /things) with String, not its result '
                'or an IgataRawResponse',
          ),
        ),
      );
    });

    test('is itself with headers, a context or a fetch', () {
      expect(fake.baseUrl, isNull);
      expect(fake.withHeaders({'x-a': 'a'}), same(fake));
      expect(fake.withContext(1), same(fake));
      expect(fake.withFetch((next) => next), same(fake));
    });

    test('a send wraps it', () async {
      final keys = <String>[];
      final wrapped = fake.withSend((next) {
        Future<R> send<R>(IgataOperation<ApiSchema, R> operation) {
          keys.add('$operation');
          return next(operation);
        }

        return send;
      });
      expect(
        await wrapped.withContext(1).getThing(id: 2).dataOrThrow,
        const Thing(id: 2),
      );
      expect(keys, ['GetThingOperation(GET /things/2)']);
    });
  });
}
