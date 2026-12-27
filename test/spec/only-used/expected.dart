/// Keeps the number it has beside user.
class User2 {
  Address? address;
}

/// Used in User alone.
class Address {
  String? city;
}

class Dog {
  required String bark;
}

/// Sent, never received.
class AccountInput {
  String? name;
}

enum Sort {
  asc('asc'),
  desc('desc'),
}

/// What the data of an event is decoded with.
class Chunk {
  Delta? delta;
}

/// Used in Chunk alone.
class Delta {
  String? text;
}

class LogEntry {
  int? line;
}

/// What the text of a parameter is encoded with.
class FilterInput {
  String? room;
}

// GET /users
query listUsers: ListUsersOperation -> ListUsersResult {
  Sort? sort; // query
  /// The users
  200 ListUsersResult200: List<User2> (application/json);
  unexpected ListUsersResultUnexpected;
  other ListUsersResultOther;
  future ListUsersResultFuture;
  dataOrThrow: List<User2>;
  dataOrNull: List<User2>?;
}

// GET /dog
query getDog: GetDogOperation -> GetDogResult {
  /// The dog
  200 GetDogResult200: Dog (application/json);
  unexpected GetDogResultUnexpected;
  other GetDogResultOther;
  future GetDogResultFuture;
  dataOrThrow: Dog;
  dataOrNull: Dog?;
}

// PUT /account
mutation saveAccount: SaveAccountOperation -> SaveAccountResult {
  required AccountInput body; // application/json
  /// Saved
  204 SaveAccountResult204;
  unexpected SaveAccountResultUnexpected;
  other SaveAccountResultOther;
  future SaveAccountResultFuture;
  dataOrThrow: void;
}

// GET /chat
query watchChat: WatchChatOperation -> WatchChatResult {
  String? filter; // query
  /// Chunks, and the end
  200 WatchChatResult200: Stream<IgataServerSentEvent> (text/event-stream);
  /// Lines of a schema inside one not used
  202 WatchChatResult202: Stream<Object?> (application/jsonl);
  unexpected WatchChatResultUnexpected;
  other WatchChatResultOther;
  future WatchChatResultFuture;
  dataOrThrow: Object?;
  dataOrNull: Object?;
}
