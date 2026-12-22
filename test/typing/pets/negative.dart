import 'api.dart';

void misuse(GetPetResult result, ApiClient client) {
  GetPetOperation(id: '1'); // expect_error: argument_type_not_assignable
  GetPetOperation(); // expect_error: missing_required_argument
  PetInput(id: 1, name: 'Rex'); // expect_error: undefined_named_parameter
  ChoiceObject1(a: 'x', b: 'y'); // expect_error: undefined_named_parameter
  Pet(name: 'Rex').copyWith(id: 1); // expect_error: argument_type_not_assignable
  switch (result) { // expect_error: non_exhaustive_switch_statement
    case GetPetResult200():
      break;
  }
  client.putPet(id: 1, body: PetInput(name: 'Rex')).dataOrNull; // expect_error: undefined_getter
  client.getGone().dataOrNull; // expect_error: undefined_getter
  client.getNull().dataOrNull; // expect_error: undefined_getter
  result.when(on200: (pet) => pet.name, on404: () => ''); // expect_error: missing_required_argument
  result.when(on200: (pet) => pet.id, on404: (data) => 0, onUnexpected: (status) => 0); // expect_error: argument_type_not_assignable
  result.when(on200: (pet) => pet.id, on404: () => 0, onUnexpected: () => 0); // expect_error: argument_type_not_assignable
  client.getPet(id: 1).when(on200: (pet) => 0, onUnexpected: (status) => 0); // expect_error: missing_required_argument
  result.maybeWhen(on404: () => 0); // expect_error: missing_required_argument
  client.getPet(id: 1).maybeWhen(on200: (pet) => 0); // expect_error: missing_required_argument
  result.maybeWhen(on404: (data) => 0, orElse: (result) => 0); // expect_error: argument_type_not_assignable
  ApiDispatcher; // expect_error: undefined_identifier
  FakeApiClient; // expect_error: undefined_identifier
}

void others(GetPetResult result) {
  switch (result) { // expect_error: non_exhaustive_switch_statement
    case GetPetResultOther():
      break;
  }
}

void sentOther(IgataStatusException<GetPetResultOther> e) {
  switch (e.result) {
    case GetPetResult200(): // expect_error: pattern_never_matches_value_type
      break;
    default:
      break;
  }
}
