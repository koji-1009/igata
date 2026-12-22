import 'dart:async';
import 'dart:convert';

import 'package:test/test.dart';

import 'api.dart';

// The recipes, as doc/recipes.md writes them.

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

// What they are run with.

/// The response with the pet [id].
IgataRawResponse pet(int id) => IgataRawResponse(
  statusCode: 200,
  body: utf8.encode('{"id": $id, "name": "Tama"}'),
);

/// The id of the pet [request] asks for.
int idOf(IgataRawRequest request) => int.parse(request.url.pathSegments.last);

/// The tokens of a server that takes the last one it gave, held by a client
/// whose token is an earlier one.
final class Rotated implements Tokens {
  int _held = 0;

  int _taken = 1;

  /// How many were asked for.
  int refreshes = 0;

  /// Whether the server gives none.
  bool refuses = false;

  /// What reading the token in use waits for.
  Completer<void>? reading;

  /// Has the server take the last one it gave no more.
  void revoke() => _taken++;

  @override
  Future<String> current() async {
    await reading?.future;
    return 'token$_held';
  }

  @override
  Future<String> refresh() async {
    refreshes++;
    await pumpEventQueue();
    if (refuses) throw StateError('refused');
    return 'token${_held = ++_taken}';
  }

  /// What the server answers [request].
  IgataRawResponse answer(IgataRawRequest request) =>
      request.headers['authorization'] == 'Bearer token$_taken'
      ? pet(idOf(request))
      : IgataRawResponse(statusCode: 401);
}

void main() {
  group('withAuth', () {
    test(
      'gets one new token for the requests that get a 401 together',
      () async {
        final tokens = Rotated();
        final api = ApiClient(
          fetch: withAuth((request) async {
            await pumpEventQueue();
            return tokens.answer(request);
          }, tokens),
        );
        final pets = await Future.wait([
          for (var id = 1; id <= 5; id++) api.getPet(id: id).dataOrThrow,
        ]);
        expect([for (final pet in pets) pet.id], [1, 2, 3, 4, 5]);
        expect(tokens.refreshes, 1);
      },
    );

    test('and none for one whose 401 comes after it', () async {
      final tokens = Rotated();
      final late = Completer<void>();
      final api = ApiClient(
        fetch: withAuth((request) async {
          // The answer is made at once, and comes when it is let.
          final response = tokens.answer(request);
          if (idOf(request) == 2 && response.statusCode == 401) {
            await late.future;
          }
          return response;
        }, tokens),
      );
      final second = api.getPet(id: 2).dataOrThrow;
      expect((await api.getPet(id: 1).dataOrThrow).id, 1);
      late.complete();
      expect((await second).id, 2);
      expect(tokens.refreshes, 1);
    });

    test('gets one for the token refused, not for an earlier one', () async {
      final tokens = Rotated();
      final late = {2: Completer<void>(), 3: Completer<void>()};
      final api = ApiClient(
        fetch: withAuth((request) async {
          final response = tokens.answer(request);
          if (response.statusCode == 401) await late[idOf(request)]?.future;
          return response;
        }, tokens),
      );
      final second = api.getPet(id: 2);
      expect((await api.getPet(id: 1).dataOrThrow).id, 1);
      // The new token is refused too, while the second request, sent with the
      // first one, asks which is in use.
      tokens.revoke();
      final third = api.getPet(id: 3);
      await pumpEventQueue();
      final reading = tokens.reading = Completer<void>();
      late[2]!.complete();
      await pumpEventQueue();
      late[3]!.complete();
      await pumpEventQueue();
      reading.complete();
      expect((await third.dataOrThrow).id, 3);
      await second;
      expect(tokens.refreshes, 2);
    });

    test('asks again where it got none', () async {
      final tokens = Rotated()..refuses = true;
      final api = ApiClient(
        fetch: withAuth((request) async => tokens.answer(request), tokens),
      );
      await expectLater(api.getPet(id: 1), throwsStateError);
      tokens.refuses = false;
      expect((await api.getPet(id: 1).dataOrThrow).id, 1);
      expect(tokens.refreshes, 2);
    });

    test("keeps a request's own authorization, and its 401", () async {
      final tokens = Rotated();
      final sent = <String?>[];
      final api = ApiClient(
        fetch: withAuth((request) async {
          sent.add(request.headers['authorization']);
          return tokens.answer(request);
        }, tokens),
      ).withHeaders({'Authorization': 'Bearer other'});
      expect((await api.getPet(id: 1)).status, 401);
      expect(sent, ['Bearer other']);
      expect(tokens.refreshes, 0);
    });
  });

  group('cached', () {
    late int sent;
    late IgataRawResponse Function(IgataRawRequest request) answer;
    late ApiClient api;

    setUp(() {
      sent = 0;
      answer = (request) => pet(idOf(request));
      api = ApiClient(
        fetch: (request) async {
          sent++;
          await pumpEventQueue();
          return answer(request);
        },
      );
    });

    test('sends a query once while it is on its way, and keeps it', () async {
      final client = cached(api);
      final pets = await Future.wait([
        for (var i = 0; i < 3; i++) client.getPet(id: 1).dataOrThrow,
      ]);
      expect([for (final pet in pets) pet.id], [1, 1, 1]);
      expect(sent, 1);
      expect((await client.getPet(id: 1).dataOrThrow).id, 1);
      expect(sent, 1);
      expect((await client.getPet(id: 2).dataOrThrow).id, 2);
      expect(sent, 2);
    });

    test('sends it again when it is old', () async {
      final client = cached(api, ttl: Duration.zero);
      await client.getPet(id: 1);
      await client.getPet(id: 1);
      expect(sent, 2);
    });

    test('keeps no result without data, and no failure', () async {
      final client = cached(api);
      answer = (request) => IgataRawResponse(statusCode: 503);
      expect((await client.getPet(id: 1)).status, 503);
      answer = (request) => throw StateError('down');
      await expectLater(client.getPet(id: 1), throwsStateError);
      answer = (request) => pet(idOf(request));
      expect((await client.getPet(id: 1).dataOrThrow).id, 1);
      expect(sent, 3);
    });

    test('sends a mutation each time', () async {
      final client = cached(api);
      answer = (request) => IgataRawResponse(statusCode: 204);
      await client.putPet(id: 1, body: const PetInput(name: 'Tama'));
      await client.putPet(id: 1, body: const PetInput(name: 'Tama'));
      expect(sent, 2);
    });
  });
}
