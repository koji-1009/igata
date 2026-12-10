import 'api.dart';

void misuse(GetPetResult result) {
  GetPetOperation(id: '1'); // expect_error: argument_type_not_assignable
  GetPetOperation(); // expect_error: missing_required_argument
  PetInput(id: 1, name: 'Rex'); // expect_error: undefined_named_parameter
  ChoiceObject1(a: 'x', b: 'y'); // expect_error: undefined_named_parameter
  switch (result) { // expect_error: non_exhaustive_switch_statement
    case GetPetResult200():
      break;
  }
}
