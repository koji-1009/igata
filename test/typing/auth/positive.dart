import '../pets/api.dart' as pets;
import 'api.dart';

/// One fetch function serves the clients of both schemas.
Future<IgataRawResponse> fetch(IgataRawRequest request) async =>
    IgataRawResponse(statusCode: 204);

final auth = AuthClient(
  baseUrl: Uri.parse('https://auth.example.com'),
  fetch: fetch,
);

/// A document without servers is served at `/`, as OpenAPI says.
final local = AuthClient(baseUrl: AuthServers.server1(), fetch: fetch);

final store = pets.ApiClient(
  baseUrl: pets.ApiServers.server1(),
  fetch: fetch,
);

Future<void> signIn() async {
  await auth.login(body: const LoginRequest(user: 'me'));
  await store.getPet(id: 1);
}
