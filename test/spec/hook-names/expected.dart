// POST /watch
mutation watch: WatchOperation -> WatchResult {
  /// watching
  202 WatchResult202;
  unexpected WatchResultUnexpected;
  other WatchResultOther;
  dataOrThrow: void;
}

/// The second by its expression.
// POST {$request.body#/b}
callback postWatchOnEvent2: PostWatchOnEvent2Callback -> PostWatchOnEvent2CallbackResponse {
  /// ok
  204 PostWatchOnEvent2CallbackResponse204;
}

/// The first by its expression.
// POST {$request.body#/a}
callback postWatchOnEvent: PostWatchOnEventCallback -> PostWatchOnEventCallbackResponse {
  /// ok
  204 PostWatchOnEventCallbackResponse204;
}

/// The second by its name: - is before _.
// POST pet_added
webhook postPetAdded2: PostPetAdded2Webhook -> PostPetAdded2WebhookResponse {
  /// ok
  204 PostPetAdded2WebhookResponse204;
}

/// The first by its name.
// POST pet-added
webhook postPetAdded: PostPetAddedWebhook -> PostPetAddedWebhookResponse {
  /// ok
  204 PostPetAddedWebhookResponse204;
}

/// A Dart word names no member here: no method is named after it.
// POST params
webhook default: DefaultWebhook -> DefaultWebhookResponse {
  String? body2; // header 'Body'
  String? fromRawRequest2; // query 'fromRawRequest'
  String? toString$; // query 'toString'
  /// Headers named as the variant's members.
  200 DefaultWebhookResponse200 {
    int? statusCode2; // 'Status-Code'
    String? body2; // 'Body'
    String? contentType2; // 'content_type'
    String? toRawResponse2; // 'To-Raw-Response'
  }
}
