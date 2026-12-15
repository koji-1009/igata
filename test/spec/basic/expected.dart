class User {
  required int id;
  required String name;
  IgataOmittable<String?> email;
  required UserRole role;
}

enum UserRole {
  admin('admin'),
  member('member'),
}

class Error {
  required String message;
}

// GET /users/{id}
query getUser: GetUserOperation -> GetUserResult {
  required int id; // path
  200 GetUserResult200: User (application/json);
  404 GetUserResult404: Error (application/json);
  unexpected GetUserResultUnexpected;
  other GetUserResultOther;
  future GetUserResultFuture;
  dataOrThrow: User;
  dataOrNull: User?;
}

// DELETE /users/{id}
mutation deleteUsersById: DeleteUsersByIdOperation -> DeleteUsersByIdResult {
  required int id; // path
  /// deleted
  204 DeleteUsersByIdResult204;
  unexpected DeleteUsersByIdResultUnexpected;
  other DeleteUsersByIdResultOther;
  future DeleteUsersByIdResultFuture;
  dataOrThrow: void;
}
