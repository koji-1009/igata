class Pet {
  int? id;
  String? name;
}

class PetInput {
  String? secret;
  String? name;
}

class PostPetGoneWebhookBody {
  int? id;
}

/// webhooks is a map of names, not an object with extensions: x- is a name like any other.
// POST x-hook
webhook postXHook: PostXHookWebhook -> PostXHookWebhookResponse {
  /// Received.
  204 PostXHookWebhookResponse204;
}

// POST newPet
webhook onNewPet: OnNewPetWebhook -> OnNewPetWebhookResponse {
  /// The API sends this, so it is the read view (readOnly kept, writeOnly left out).
  Pet? body; // application/json
  /// The receiver sends this, so it is the write view.
  200 OnNewPetWebhookResponse200: PetInput (application/json);
}

// POST petGone
webhook postPetGone: PostPetGoneWebhook -> PostPetGoneWebhookResponse {
  /// A form the API sends is its schema, which the receiver reads.
  PostPetGoneWebhookBody? body; // application/x-www-form-urlencoded
  /// Received.
  204 PostPetGoneWebhookResponse204;
}

// POST petUpdated
webhook postPetUpdated: PostPetUpdatedWebhook -> PostPetUpdatedWebhookResponse {
  /// Parameters are the read view.
  Pet? xPet; // header 'X-Pet'
  /// A parameter defined by content is its text, as an operation's is.
  String? filter; // query
  /// A form the receiver sends back is its schema, as a request's is.
  200 PostPetUpdatedWebhookResponse200: PetInput (application/x-www-form-urlencoded) {
    /// Response headers are the write view.
    PetInput? xEcho; // 'X-Echo'
  }
}
