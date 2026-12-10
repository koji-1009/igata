class Pet {
  required String name;
}

// GET /pets
query listPets: ListPetsOperation -> ListPetsResult {
  /// Next to $ref, so it applies to the referenced get too.
  String? xTrace; // header 'X-Trace'
  /// The pets.
  200 ListPetsResult200: List<Pet> (application/json);
  unexpected ListPetsResultUnexpected;
  dataOrThrow: List<Pet>;
}

// POST /pets
mutation addPet: AddPetOperation -> AddPetResult {
  /// Next to $ref, so it applies to the referenced get too.
  String? xTrace; // header 'X-Trace'
  Pet? body; // application/json
  /// Created.
  201 AddPetResult201;
  unexpected AddPetResultUnexpected;
  dataOrThrow: void;
}

// GET /cats
query getCats: GetCatsOperation -> GetCatsResult {
  required Uri server; // GetCatsServers
  /// The cats.
  200 GetCatsResult200;
  unexpected GetCatsResultUnexpected;
  dataOrThrow: void;
}

servers GetCatsServers {
  server1() => 'https://cats.example.com';
}
