class Pet {
  String? id;
}

/// Is it up: an operation under each path that shares it
// GET /health
query getHealth: GetHealthOperation -> GetHealthResult {
  200 GetHealthResult200: String (text/plain);
  unexpected GetHealthResultUnexpected;
  other GetHealthResultOther;
  dataOrThrow: String;
  dataOrNull: String?;
}

/// Is it up: an operation under each path that shares it
// GET /v2/health
query getV2Health: GetV2HealthOperation -> GetV2HealthResult {
  200 GetV2HealthResult200: String (text/plain);
  unexpected GetV2HealthResultUnexpected;
  other GetV2HealthResultOther;
  dataOrThrow: String;
  dataOrNull: String?;
}

/// A path's and a webhook's: its schema has no readOnly or writeOnly property, so it is one type in either view.
// POST /pets
mutation postPets: PostPetsOperation -> PostPetsResult {
  Pet? body; // application/json
  /// ok
  204 PostPetsResult204;
  unexpected PostPetsResultUnexpected;
  other PostPetsResultOther;
  dataOrThrow: void;
}

/// A path's and a webhook's: its schema has no readOnly or writeOnly property, so it is one type in either view.
// POST newPet
webhook postNewPet: PostNewPetWebhook -> PostNewPetWebhookResponse {
  Pet? body; // application/json
  /// ok
  204 PostNewPetWebhookResponse204;
}
