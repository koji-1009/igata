class Color {
  int? r; // 'R'
  int? g; // 'G'
}

class Query {
  String? term;
  List<String>? tags;
}

class Labels {
  String? name;
  Map<String, int> additionalProperties;
}

class GroupInvite implements Invite {
  required String group;
}

class GuildInvite implements Invite {
  required int guild;
}

sealed class Invite { // oneOf
  GroupInvite,
  GuildInvite,
}

// POST query
webhook postQuery: PostQueryWebhook -> PostQueryWebhookResponse {
  required String session; // cookie
  /// A path item's parameters are the webhook's too.
  String? xTrace; // header 'X-Trace'
  List<int>? xIds; // header 'X-Ids'
  Color? xColor; // header 'X-Color' explode
  List<int>? ids; // query style pipeDelimited
  Color? filter; // query style deepObject
  Labels? labels; // query style deepObject
  Invite? invite; // query style deepObject
  /// ok
  204 PostQueryWebhookResponse204;
}

// POST search
webhook postSearch: PostSearchWebhook -> PostSearchWebhookResponse {
  Query? q; // querystring form 'tags': pipeDelimited
  /// ok
  204 PostSearchWebhookResponse204;
}

// POST raw
webhook postRaw: PostRawWebhook -> PostRawWebhookResponse {
  String? q; // querystring
  /// ok
  204 PostRawWebhookResponse204;
}
