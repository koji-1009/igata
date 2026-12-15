import 'api.dart';

/// Every documented status, and the others, by a switch Dart checks.
String describe(GetPetResult result) => switch (result) {
      GetPetResult200(:final data) => data.name,
      GetPetResult404() => 'no such pet',
      GetPetResultUnexpected(:final status) => 'status $status',
    };

/// The documented 2xx, and every other variant as one.
String describeOther(GetPetResult result) => switch (result) {
      GetPetResult200(:final data) => data.name,
      final GetPetResultOther other => 'status ${other.status}',
    };

/// A status by itself, and the rest of the others.
String describeSome(GetPetResult result) => switch (result) {
      GetPetResult200(:final data) => data.name,
      GetPetResult404() => 'no such pet',
      final GetPetResultOther other => 'status ${other.status}',
    };

/// Every variant by `when`, each given its data, without its type's name,
/// and Unexpected its status.
String described(GetPetResult result) => result.when(
      on200: (pet) => pet.name,
      on404: () => 'no such pet',
      onUnexpected: (int status) => 'status $status',
    );

/// The data of a status whose content is `null`, and of none.
Object? nullData(GetNullResult result) =>
    result.when(on200: (data) => data, onUnexpected: (status) => 0);
String goneData(GetGoneResult result) =>
    result.when(on410: () => 'gone', onUnexpected: (status) => '');

/// `when` of a result to come.
Future<String> fetched(ApiClient client) => client.getPet(id: 1).when(
      on200: (pet) => pet.name,
      on404: () => 'no such pet',
      onUnexpected: (status) => 'status $status',
    );

/// Some variants by `maybeWhen`, the others by `orElse`, given the result.
String some(GetPetResult result) => result.maybeWhen(
      on404: () => 'no such pet',
      orElse: (GetPetResult result) => 'status ${result.status}',
    );
Future<String> someFetched(ApiClient client) =>
    client.getPet(id: 1).maybeWhen(
          on200: (pet) => pet.name,
          orElse: (result) => 'status ${result.status}',
        );

/// Each variant of a oneOf, by the keys it has.
String keyOf(Choice choice) => switch (choice) {
      ChoiceObject1(:final a) => a,
      ChoiceObject2(:final b) => b,
    };

/// A client of the API's schema sends its operations.
Future<Pet> fetchPet(ApiClient client) async {
  final result = await client.getPet(id: 1, include: 'owner');
  return result.dataOrThrow;
}

/// The data of a result to come, or null.
Future<Pet?> findPet(ApiClient client) => client.getPet(id: 1).dataOrNull;

/// The data of a result to come, or the exception of the others, whose
/// result a switch over the others alone reads.
Future<String> petName(ApiClient client) async {
  try {
    final Pet pet = await client.getPet(id: 1).dataOrThrow;
    return pet.name;
  } on IgataStatusException<GetPetResultOther> catch (e) {
    return switch (e.result) {
      GetPetResult404() => 'no such pet',
      GetPetResultUnexpected(:final status) => 'status $status',
    };
  }
}

/// Every result is an [IgataResult]; one with data an [IgataDataResult].
IgataResult<void> stored(PutPetResult result) => result;
IgataResult<Never> gone(GetGoneResult result) => result;
IgataResult<Null> nothing(GetNullResult result) => result;
IgataDataResult<Pet> found(GetPetResult result) => result;

/// The others are an [IgataOtherResult], which an exception of any operation
/// holds.
IgataOtherResult other(GetPetResultOther result) => result;
int failed(IgataStatusException e) => e.result.status;

/// The write view has no readOnly id, which is not required; an optional
/// nullable property is left out, null, or a value. A void result to come
/// throws or completes.
Future<void> store(ApiClient api, int id, Pet pet) async {
  final int? read = pet.id;
  await api.putPet(
    id: read ?? id,
    body: PetInput(name: pet.name, tag: const IgataPresent(null)),
  );
  await api.send(PutPetOperation(id: id, body: PetInput(name: pet.name)));
  await api.putPet(id: id, body: PetInput(name: pet.name)).dataOrThrow;
}

/// A fake answers each operation, by a switch Dart checks.
final fake = ApiClient.fake(
  (operation) => switch (operation) {
    GetPetOperation(:final id) => IgataRawResponse(statusCode: id == 1 ? 200 : 404),
    PutPetOperation() => IgataRawResponse(statusCode: 204),
    GetGoneOperation() => IgataRawResponse(statusCode: 410),
    GetNullOperation() => IgataRawResponse(statusCode: 200),
  },
);

/// A server, with its variable.
final client = ApiClient(
  baseUrl: ApiServers.server1(region: 'us'),
  fetch: (request) async => IgataRawResponse(statusCode: 204),
);

/// Headers, a context, a fetch and a send of the client's own, each kept by
/// the others.
final ApiClient configured = client
    .withSend((next) {
      Future<R> send<R>(IgataOperation<ApiSchema, R> operation) async {
        if (operation is! IgataQueryOperation) return next(operation);
        try {
          return await next(operation);
        } on IgataResponseBodyException {
          return next(operation);
        }
      }

      return send;
    })
    .withHeaders({'idempotency-key': 'k'})
    .withContext(const Duration(seconds: 5))
    .withFetch((next) => (request) => next(request));

/// The cache of doc/recipes.md: keyed by the operation, of the results
/// dataOrThrow returns for.
ApiClient cached(ApiClient api, {Duration ttl = const Duration(seconds: 30)}) {
  final results = <Object, (DateTime, Object?)>{};
  final pending = <Object, Future<Object?>>{};
  return api.withSend((next) {
    Future<R> send<R>(IgataOperation<ApiSchema, R> operation) async {
      if (operation is! IgataQueryOperation) return next(operation);
      if (results[operation] case (final at, final R result)
          when DateTime.now().difference(at) < ttl) {
        return result;
      }
      final result =
          await (pending[operation] ??= next(
                operation,
              ).whenComplete(() => pending.remove(operation)))
              as R;
      if (result is! IgataOtherResult) {
        results[operation] = (DateTime.now(), result);
      }
      return result;
    }

    return send;
  });
}
