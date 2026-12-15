class Pet {
  required String name;
}

typedef MaybeName = String?;

typedef Nothing = Null;

typedef GetPetResultOther = String;

// GET /pet
query getPet: GetPetOperation -> GetPetResult {
  /// pet
  200 GetPetResult200: Pet (application/json);
  unexpected GetPetResultUnexpected;
  other GetPetResultOther2;
  future GetPetResultFuture;
  dataOrThrow: Pet;
  dataOrNull: Pet?;
}

// PUT /pet
mutation putPet: PutPetOperation -> PutPetResult {
  /// replaced
  200 PutPetResult200: Pet (application/json);
  /// unchanged
  204 PutPetResult204;
  unexpected PutPetResultUnexpected;
  other PutPetResultOther;
  future PutPetResultFuture;
  dataOrThrow: Pet?;
  dataOrNull: Pet?;
}

// POST /pet
mutation postPet: PostPetOperation -> PostPetResult {
  /// existing
  200 PostPetResult200: Pet (application/json);
  /// created
  201 PostPetResult201: GetPetResultOther (application/json);
  unexpected PostPetResultUnexpected;
  other PostPetResultOther;
  future PostPetResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}

// DELETE /pet
mutation deletePet: DeletePetOperation -> DeletePetResult {
  /// deleted
  204 DeletePetResult204;
  unexpected DeletePetResultUnexpected;
  other DeletePetResultOther;
  future DeletePetResultFuture;
  dataOrThrow: void;
}

// GET /maybe
query getMaybe: GetMaybeOperation -> GetMaybeResult {
  /// name
  200 GetMaybeResult200: MaybeName (application/json);
  unexpected GetMaybeResultUnexpected;
  other GetMaybeResultOther;
  future GetMaybeResultFuture;
  dataOrThrow: MaybeName;
  dataOrNull: MaybeName;
}

// GET /missing
query getMissing: GetMissingOperation -> GetMissingResult {
  /// not found
  404 GetMissingResult404;
  unexpected GetMissingResultUnexpected;
  other GetMissingResultOther;
  future GetMissingResultFuture;
  dataOrThrow: Never;
}

// GET /null
query getNull: GetNullOperation -> GetNullResult {
  /// null
  200 GetNullResult200: Null (application/json);
  unexpected GetNullResultUnexpected;
  other GetNullResultOther;
  future GetNullResultFuture;
  dataOrThrow: Null;
}

// GET /nothing
query getNothing: GetNothingOperation -> GetNothingResult {
  /// null
  200 GetNothingResult200: Nothing (application/json);
  unexpected GetNothingResultUnexpected;
  other GetNothingResultOther;
  future GetNothingResultFuture;
  dataOrThrow: Nothing;
}

// GET /never
query getNever: GetNeverOperation -> GetNeverResult {
  /// no value
  200 GetNeverResult200: Never (application/json);
  unexpected GetNeverResultUnexpected;
  other GetNeverResultOther;
  future GetNeverResultFuture;
  dataOrThrow: Never;
}
