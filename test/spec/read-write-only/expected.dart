/// A user, whose readOnly id and writeOnly password it requires, so 3.1 has them both ways.
class User {
  required int id;
  required String name;
  required String password;
  Team? team;
}

class Team {
  String? slug;
  List<User>? members;
}

/// A user, whose readOnly id and writeOnly password it requires, so 3.1 has them both ways.
class UserInput2 {
  required int id;
  required String name;
  required String password;
  TeamInput? team;
}

class TeamInput {
  List<UserInput2>? members;
}

class Tag {
  String? label;
}

typedef UserInput = String;

class PatchUsersByIdRequest {
  String? nick;
}

class PatchUsersByIdResponse200 {
  String? nick;
}

// POST /users
mutation createUser: CreateUserOperation -> CreateUserResult {
  required UserInput2 body; // application/json
  /// Requests use the write view of User, responses the read view.
  201 CreateUserResult201: User (application/json);
  unexpected CreateUserResultUnexpected;
  other CreateUserResultOther;
  future CreateUserResultFuture;
  dataOrThrow: User;
  dataOrNull: User?;
}

// PATCH /users/{id}
mutation patchUsersById: PatchUsersByIdOperation -> PatchUsersByIdResult {
  required int id; // path
  PatchUsersByIdRequest? body; // application/json
  /// Inline schemas follow the same rule.
  200 PatchUsersByIdResult200: PatchUsersByIdResponse200 (application/json);
  unexpected PatchUsersByIdResultUnexpected;
  other PatchUsersByIdResultOther;
  future PatchUsersByIdResultFuture;
  dataOrThrow: PatchUsersByIdResponse200;
  dataOrNull: PatchUsersByIdResponse200?;
}
