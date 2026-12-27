# Recipes

Working patterns for the client, with each of the adapters `igata init -a` writes (`dart:io`, `package:http`, `package:dio`). The rules they rely on are in [client](client.md). The adapters and the runtime are your own files: the recipes that edit one say which.

The examples use a document with `getPet` (`GET /pets/{id}`, `200` a `Pet`) and `putPet` (`PUT /pets/{id}`, `204`), generated with the default `--name Api`.

## 1. Authentication, and a refresh after 401

A wrapper of the `IgataHttpFetch` adds the token to every request, and on a 401 gets a new token and sends the request once more:

```dart
abstract interface class Tokens {
  /// The token in use: the last one [refresh] got.
  Future<String> current();

  /// Gets a new token.
  Future<String> refresh();
}

IgataHttpFetch withAuth(IgataHttpFetch next, Tokens tokens) {
  // The new token on its way for each one refused, shared by the requests that
  // were sent with it.
  final refreshing = <String, Future<String>>{};
  Future<String> newerThan(String token) async {
    // Another request may have refreshed it since this one was sent.
    final current = await tokens.current();
    return current == token ? tokens.refresh() : current;
  }

  return (request) async {
    IgataRawRequest signed(String token) => request.copyWith(
      // The request's own authorization (api.withHeaders) wins.
      headers: {'authorization': 'Bearer $token', ...request.headers},
    );
    final token = await tokens.current();
    final response = await next(signed(token));
    if (response.statusCode != 401 ||
        request.headers.containsKey('authorization') ||
        request.bodyStream != null) {
      return response;
    }
    // A response asked for as a stream is still open: read it to its end.
    await response.bodyStream?.drain<void>();
    final newer = refreshing[token] ??= newerThan(token).whenComplete(() {
      // A block: whenComplete waits for a future its function returns, and
      // remove returns this one.
      refreshing.remove(token);
    });
    return next(signed(await newer));
  };
}

final api = ApiClient(
  baseUrl: Uri.parse('https://api.example.com'),
  fetch: withAuth(httpFetch(http.Client()), tokens), // or ioFetch, dioFetch
);
```

- Requests that get a 401 together share one `refresh`, and one whose 401 comes after it takes the token it got: a second `refresh` may end the first one's token.
- The token goes before `...request.headers`, so a request that has its own (`api.withHeaders({'authorization': 'Bearer other'})`) keeps it, and is not retried with another.
- A request with a `bodyStream` (an `IgataBinaryContent.stream`, a multipart body with a part of one, a JSON Lines body) can be read once: it is not sent again, and its 401 is the result.
- `api.withFetch((next) => withAuth(next, tokens))` adds the same to a client that exists.

## 2. Timeouts

For every request:

```dart
// dart:io
final io = ioFetch(HttpClient()..connectionTimeout = const Duration(seconds: 5));

// package:dio
final dio = dioFetch(Dio(BaseOptions(
  connectTimeout: const Duration(seconds: 5),
  receiveTimeout: const Duration(seconds: 30),
)));

// any adapter: the whole request
IgataHttpFetch withTimeout(IgataHttpFetch next, Duration limit) =>
    (request) => next(request).timeout(limit);
```

`Future.timeout` throws `TimeoutException` to the caller and stops waiting, but does not stop the request: to stop it, cancel it (below).

For one request, pass the time as the request's context, which the client gives the `IgataHttpFetch`:

```dart
IgataHttpFetch withRequestTimeout(IgataHttpFetch next) => (request) => switch (request.context) {
  final Duration limit => next(request).timeout(limit),
  _ => next(request),
};

final pet = await api.withContext(const Duration(seconds: 2)).getPet(id: 1).dataOrThrow;
```

With dio, `dio_fetch.dart` can take a record of a `CancelToken` and a timeout, and pass both to dio. Replace its `if (request.context case …)`, and give the `Options` the `receiveTimeout`:

```dart
    final cancelToken = CancelToken();
    final (token, receiveTimeout) = switch (request.context) {
      final CancelToken token => (token, null),
      final Duration timeout => (null, timeout),
      (:final CancelToken? cancelToken, :final Duration? receiveTimeout) =>
        (cancelToken, receiveTimeout),
      _ => (null, null),
    };
    if (token != null) {
      unawaited(
        token.whenCancel.then((e) {
          if (!cancelToken.isCancelled) cancelToken.cancel(e.error);
        }),
      );
    }
    final response = await dio.requestUri<Object?>(
      request.url,
      data: request.bodyStream ?? request.body,
      cancelToken: cancelToken,
      options: Options(
        method: request.method,
        headers: request.headers,
        receiveTimeout: receiveTimeout,
        responseType:
            request.streamResponse ? ResponseType.stream : ResponseType.bytes,
        validateStatus: (_) => true,
      ),
    );
```

```dart
await api
    .withContext((cancelToken: token, receiveTimeout: const Duration(seconds: 5)))
    .getPet(id: 1);
```

## 3. Cancelling a request

### dio

`dio_fetch.dart` as `igata init` writes it cancels the request where a `CancelToken` context is cancelled:

```dart
final token = CancelToken();
final result = api.withContext(token).getPet(id: 1);
// later
token.cancel('left the page');
await result; // throws DioException, type DioExceptionType.cancel
```

### package:http

`http` 1.5 and later aborts an `AbortableRequest` when its `abortTrigger` completes. In `http_fetch.dart`, make the requests abortable by a `Completer<void>` context:

```dart
    final abort = switch (request.context) {
      final Completer<void> completer => completer.future,
      _ => null,
    };
    // in place of http.StreamedRequest(request.method, request.url)
    final streamed = http.AbortableStreamedRequest(
      request.method,
      request.url,
      abortTrigger: abort,
    );
    // in place of http.Request(request.method, request.url)
    final whole = http.AbortableRequest(
      request.method,
      request.url,
      abortTrigger: abort,
    );
```

```dart
final abort = Completer<void>();
final result = api.withContext(abort).getPet(id: 1);
abort.complete();
await result; // throws http.RequestAbortedException
```

### dart:io

`HttpClientRequest.abort()` stops a request until its response's status and headers have arrived, and does nothing after that. In `io_fetch.dart`, after `client.openUrl(…)`:

```dart
    if (request.context case final Completer<void> abort) {
      unawaited(abort.future.then((_) => outgoing.abort()));
    }
```

`unawaited` is `dart:async`'s. The caller completes the `Completer` as with `package:http`. A request whose response has not arrived then throws an `HttpException`; a response that has arrived is read to its end. To stop one read as a stream, cancel its subscription (see [Streams](client.md#streams)).

## 4. Retrying queries, not mutations

`withSend` wraps the sending of each operation, which says whether it is safe to repeat: an `IgataQueryOperation` (`GET`, `HEAD`, `OPTIONS`, `TRACE`, `QUERY`) is, an `IgataMutationOperation` (`POST`, `PUT`, `PATCH`, `DELETE`, …) may not be, and is sent once.

```dart
ApiClient retrying(ApiClient api, {int attempts = 3}) => api.withSend((next) {
  Future<R> send<R>(IgataOperation<ApiSchema, R> operation) async {
    if (operation is! IgataQueryOperation) return next(operation);
    for (var attempt = 1; ; attempt++) {
      final delay = Duration(milliseconds: 200 << (attempt - 1));
      try {
        final result = await next(operation);
        // A 503 is a result, not an exception.
        if (result case IgataResult(status: 503) when attempt < attempts) {
          await Future<void>.delayed(delay);
          continue;
        }
        return result;
      } on IOException {
        // dart:io's network errors; http.ClientException for package:http,
        // DioException (but cancel) for dio.
        if (attempt == attempts) rethrow;
        await Future<void>.delayed(delay);
      }
    }
  }

  return send;
});
```

- Dart has no generic function literal, so the function `withSend` takes returns a local function, `send`, generic as `IgataSend<ApiSchema>` is.
- The other `with` methods keep it: `retrying(api).withContext(token).getPet(id: 1)` is retried and can be cancelled.

`ApiClient.fake` runs it without HTTP:

```dart
test('retries a query, and sends a mutation once', () async {
  var calls = 0;
  final api = retrying(
    ApiClient.fake(
      (operation) => switch (operation) {
        GetPetOperation() => ++calls < 3
            ? IgataRawResponse(statusCode: 503)
            : IgataRawResponse(
                statusCode: 200,
                body: utf8.encode('{"id": 1, "name": "Tama"}'),
              ),
        PutPetOperation() => throw const SocketException('down'),
      },
    ),
  );
  expect((await api.getPet(id: 1).dataOrThrow).name, 'Tama');
  expect(calls, 3);
  await expectLater(
    api.putPet(id: 1, body: PetInput(name: 'Tama')),
    throwsA(isA<SocketException>()),
  );
});
```

## 5. Logging, caching, and sending a request once

`withSend` sees each operation and its result.

- An operation compares by every argument, so it is the key of a cache in memory.
- Its `toString`, its class, method, path and query (`GetPetOperation(GET /pets/1)`), names it in a log.
- A result is one `dataOrThrow` returns for, a 2xx status the document lists, where it is not an `IgataOtherResult`.

```dart
ApiClient logged(ApiClient api, void Function(String) log) => api.withSend((next) {
  Future<R> send<R>(IgataOperation<ApiSchema, R> operation) async {
    final watch = Stopwatch()..start();
    try {
      final result = await next(operation);
      if (result case IgataResult(:final status)) {
        log('$operation: $status in ${watch.elapsedMilliseconds} ms'
            '${result is IgataOtherResult ? ' (no data)' : ''}');
      }
      return result;
    } on IgataResponseBodyException catch (e) {
      log('$operation: ${e.message}');
      rethrow;
    }
  }

  return send;
});
```

- A result whose status the document does not give the data of is returned, not thrown. `IgataStatusException` is thrown later, by `dataOrThrow`, where the caller asks for the data: for the results logged above as `(no data)`, an undocumented 2xx too. Catch it where `dataOrThrow` is called (`on IgataStatusException<GetPetResultOther> catch (e)`).
- An exception of the `IgataHttpFetch` (a network error) passes through `next` too: catch `Object` there to log every failure.

A cache of query results, which also sends a request once while the same one is on its way:

```dart
ApiClient cached(ApiClient api, {Duration ttl = const Duration(seconds: 30)}) {
  // Keyed by the operation, which compares by every argument.
  final results = <Object, (DateTime, Object?)>{};
  final pending = <Object, Future<Object?>>{};
  return api.withSend((next) {
    Future<R> send<R>(IgataOperation<ApiSchema, R> operation) async {
      if (operation is! IgataQueryOperation) return next(operation);
      if (results[operation] case (final at, final R result)
          when DateTime.now().difference(at) < ttl) {
        return result;
      }
      final sent = pending[operation] ??= next(operation).whenComplete(() {
        // A block: whenComplete waits for a future its function returns, and
        // remove returns this one.
        pending.remove(operation);
      });
      final result = await sent as R;
      // Only a result dataOrThrow returns for.
      if (result is! IgataOtherResult) {
        results[operation] = (DateTime.now(), result);
      }
      return result;
    }

    return send;
  });
}
```

- The operation holds its own parameters, headers and cookies among them, its body (a `QUERY` operation's search) and its server. It does not hold the client's: not the host, the base URL, the headers of `withHeaders` or of the `IgataHttpFetch`. Use one cache per client, and none for queries whose answer depends on such a header (the user of `authorization`).
- A result whose `data` is a `Stream` (`text/event-stream`, JSON Lines), or can be a variant that holds one, can be listened to once: leave those operations out.
