/// The word of a list variant is its item's name, which starts with the union's here: the variant has it alone.
sealed class Pet { // oneOf
  PetString(String),
  Pet2List(List<Pet2>),
}

class Pet2 {
  String? x;
}
