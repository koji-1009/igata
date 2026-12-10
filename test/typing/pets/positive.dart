import 'api.dart';

/// Every documented status, and the others, by a switch Dart checks.
String describe(GetPetResult result) => switch (result) {
      GetPetResult200(:final data) => data.name,
      GetPetResult404() => 'no such pet',
      GetPetResultUnexpected(:final status) => 'status $status',
    };

/// Each variant of a oneOf, by the keys it has.
String keyOf(Choice choice) => switch (choice) {
      ChoiceObject1(:final a) => a,
      ChoiceObject2(:final b) => b,
    };

/// A client of the API's schema sends its operations.
Future<Pet> fetchPet(ApiClient<ApiSchema> client) async {
  final result = await client.getPet(id: 1, include: 'owner');
  return result.dataOrThrow;
}

/// The write view has no readOnly id; an optional nullable property is
/// left out, null, or a value.
Future<void> store(ApiDispatcher<ApiSchema> api, Pet pet) async {
  await api.putPet(
    id: pet.id,
    body: PetInput(name: pet.name, tag: const Present(null)),
  );
  await api.send(PutPetOperation(id: pet.id, body: PetInput(name: pet.name)));
}

/// A fake answers each operation, by a switch Dart checks.
final fake = FakeApiClient<ApiSchema>(
  (operation) => switch (operation) {
    GetPetOperation(:final id) => RawResponse(statusCode: id == 1 ? 200 : 404),
    PutPetOperation() => RawResponse(statusCode: 204),
  },
);

/// A server, with its variable.
final client = ApiClient<ApiSchema>(
  baseUrl: ApiServers.server1(region: 'us'),
  fetch: (request) async => RawResponse(statusCode: 204),
);
