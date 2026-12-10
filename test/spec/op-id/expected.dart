// GET /users
query listUsers: ListUsersOperation -> ListUsersResult {
  /// ok
  200 ListUsersResult200;
  unexpected ListUsersResultUnexpected;
  dataOrThrow: void;
}

// POST /users
mutation usersCreate: UsersCreateOperation -> UsersCreateResult {
  /// created
  201 UsersCreateResult201;
  unexpected UsersCreateResultUnexpected;
  dataOrThrow: void;
}

// POST /messages
mutation send$: SendOperation -> SendResult {
  /// accepted
  202 SendResult202;
  unexpected SendResultUnexpected;
  dataOrThrow: void;
}

// GET /items
query fetch$: FetchOperation -> FetchResult {
  /// ok
  200 FetchResult200;
  unexpected FetchResultUnexpected;
  dataOrThrow: void;
}

// PUT /items
mutation new$: NewOperation -> NewResult {
  /// replaced
  204 NewResult204;
  unexpected NewResultUnexpected;
  dataOrThrow: void;
}
