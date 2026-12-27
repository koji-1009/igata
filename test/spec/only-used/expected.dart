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
