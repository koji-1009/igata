class Subscription {
  required String callbackUrl;
  String? id;
}

class SubscriptionInput {
  required String callbackUrl;
}

class Event {
  String? id;
}

class EventInput {
  String? secret;
}

class Ack {
  bool? ok;
}

class AckInput {
  String? token;
  bool? ok;
}

// POST /subscriptions
mutation subscribe: SubscribeOperation -> SubscribeResult {
  required SubscriptionInput body; // application/json
  /// ok
  201 SubscribeResult201;
  unexpected SubscribeResultUnexpected;
  other SubscribeResultOther;
  dataOrThrow: void;
}

/// The API sends the request, the read view, and reads the response, the write view, as for a webhook.
// POST {$request.body#/callbackUrl}
callback postSubscribeEvent: PostSubscribeEventCallback -> PostSubscribeEventCallbackResponse {
  required Event body; // application/json
  /// received
  200 PostSubscribeEventCallbackResponse200: AckInput (application/json);
}

// GET {$request.body#/pingUrl}
callback ping: PingCallback -> PingCallbackResponse {
  /// ok
  204 PingCallbackResponse204;
}
