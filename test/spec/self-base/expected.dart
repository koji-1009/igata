class User {
  required int id;
}

typedef Code = String;

class Error {
  required Code code;
  Detail? detail;
  Code? again;
}

typedef Detail = String;

// GET /users/{id}
query getUsersById: GetUsersByIdOperation -> GetUsersByIdResult {
  required int id; // path
  200 GetUsersByIdResult200: User (application/json) {
    Code? xCode; // 'X-Code'
  }
  404 GetUsersByIdResult404: Error (application/json);
  409 GetUsersByIdResult409: User (application/json);
  unexpected GetUsersByIdResultUnexpected;
  other GetUsersByIdResultOther;
  future GetUsersByIdResultFuture;
  dataOrThrow: User;
  dataOrNull: User?;
}
