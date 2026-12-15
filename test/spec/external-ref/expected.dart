class User {
  int? id;
  required String name;
  Address? address;
  List<User>? friends;
  Error? lastError;
}

class Address implements RegionOffice {
  required String city;
  RegionCountry? country;
}

class Region {
  RegionCountry? country;
  RegionOffice? office;
}

class RegionCountry {
  CountryCode? code;
}

typedef CountryCode = String;

sealed class RegionOffice { // anyOf
  Address,
  RegionOfficeString,
}

enum RegionOfficeString implements RegionOffice {
  y('y'),
}

class Error {
  required String message;
}

class UserInput {
  required String name;
  Address? address;
  List<UserInput>? friends;
  Error? lastError;
}

class DeleteUsersByIdResponse409 {
  required String reason;
  required String message;
}

// GET /users/{id}
query getUser: GetUserOperation -> GetUserResult {
  required int id; // path
  /// the user
  200 GetUserResult200: User (application/json);
  /// not found
  404 GetUserResult404: Error (application/json);
  unexpected GetUserResultUnexpected;
  other GetUserResultOther;
  future GetUserResultFuture;
  dataOrThrow: User;
  dataOrNull: User?;
}

// PUT /users/{id}
mutation putUsersById: PutUsersByIdOperation -> PutUsersByIdResult {
  required int id; // path
  required UserInput body; // application/json
  /// saved
  204 PutUsersByIdResult204;
  unexpected PutUsersByIdResultUnexpected;
  other PutUsersByIdResultOther;
  future PutUsersByIdResultFuture;
  dataOrThrow: void;
}

// DELETE /users/{id}
mutation deleteUsersById: DeleteUsersByIdOperation -> DeleteUsersByIdResult {
  required int id; // path
  /// the user cannot be deleted
  409 DeleteUsersByIdResult409: DeleteUsersByIdResponse409 (application/json);
  unexpected DeleteUsersByIdResultUnexpected;
  other DeleteUsersByIdResultOther;
  future DeleteUsersByIdResultFuture;
  dataOrThrow: Never;
}
