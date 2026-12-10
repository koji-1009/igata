import '../pets/api.dart' as pets;
import 'api.dart';

/// One fetch function serves the clients of both schemas.
Future<RawResponse> fetch(RawRequest request) async =>
    RawResponse(statusCode: 204);

final auth = ApiClient<AuthSchema>(
  baseUrl: Uri.parse('https://auth.example.com'),
  fetch: fetch,
);

final store = ApiClient<pets.ApiSchema>(
  baseUrl: pets.ApiServers.server1(),
  fetch: fetch,
);

Future<void> signIn() async {
  await auth.login(body: const LoginRequest(user: 'me'));
  await store.getPet(id: 1);
}
