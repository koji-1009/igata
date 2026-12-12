class Pet {
  String? id;
}

/// Is it up
// GET /health
query health: HealthOperation -> HealthResult {
  200 HealthResult200: String (text/plain);
  unexpected HealthResultUnexpected;
  other HealthResultOther;
  dataOrThrow: String;
  dataOrNull: String?;
}

/// Is it up
// GET /v2/health
query health2: Health2Operation -> Health2Result {
  200 Health2Result200: String (text/plain);
  unexpected Health2ResultUnexpected;
  other Health2ResultOther;
  dataOrThrow: String;
  dataOrNull: String?;
}

/// A path's and a webhook's: its schema has no readOnly or writeOnly property, so it is one type in either view.
// POST /pets
mutation addPet: AddPetOperation -> AddPetResult {
  Pet? body; // application/json
  /// ok
  204 AddPetResult204;
  unexpected AddPetResultUnexpected;
  other AddPetResultOther;
  dataOrThrow: void;
}

/// A path's and a webhook's: its schema has no readOnly or writeOnly property, so it is one type in either view.
// POST newPet
webhook addPet: AddPetWebhook -> AddPetWebhookResponse {
  Pet? body; // application/json
  /// ok
  204 AddPetWebhookResponse204;
}
