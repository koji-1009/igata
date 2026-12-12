import '../pets/api.dart' as pets;
import 'api.dart';

AuthClient asAuth(pets.ApiClient store) => store; // expect_error: return_of_invalid_type

void misuse(AuthClient auth, pets.ApiClient store) {
  auth.send<pets.GetPetResult>(const pets.GetPetOperation(id: 1)); // expect_error: argument_type_not_assignable
  store.send<LoginResult>(const LoginOperation(body: LoginRequest(user: 'me'))); // expect_error: argument_type_not_assignable
}
