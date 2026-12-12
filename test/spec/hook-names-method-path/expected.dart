// POST /subs
mutation postSubs: PostSubsOperation -> PostSubsResult {
  /// ok
  201 PostSubsResult201;
  unexpected PostSubsResultUnexpected;
  other PostSubsResultOther;
  dataOrThrow: void;
}

/// Named by its method, its operation's name and its own.
// POST {$request.body#/url}
callback postPostSubsEvent: PostPostSubsEventCallback -> PostPostSubsEventCallbackResponse {
  /// ok
  204 PostPostSubsEventCallbackResponse204;
}

/// Named by its method and name.
// POST newPet
webhook postNewPet: PostNewPetWebhook -> PostNewPetWebhookResponse {
  /// ok
  204 PostNewPetWebhookResponse204;
}
