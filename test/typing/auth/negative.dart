import '../pets/api.dart' as pets;
import 'api.dart';

void misuse(ApiClient<AuthSchema> auth, ApiClient<pets.ApiSchema> store) {
  auth.send<pets.GetPetResult>(const pets.GetPetOperation(id: 1)); // expect_error: argument_type_not_assignable
  store.send<LoginResult>(const LoginOperation(body: LoginRequest(user: 'me'))); // expect_error: argument_type_not_assignable
}
