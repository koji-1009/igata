// GET /users
query listUsers: ListUsersOperation -> ListUsersResult {
  /// ok
  200 ListUsersResult200;
  unexpected ListUsersResultUnexpected;
  other ListUsersResultOther;
  dataOrThrow: void;
}

// POST /users
mutation usersCreate: UsersCreateOperation -> UsersCreateResult {
  /// created
  201 UsersCreateResult201;
  unexpected UsersCreateResultUnexpected;
  other UsersCreateResultOther;
  dataOrThrow: void;
}

// POST /messages
mutation send$: SendOperation -> SendResult {
  /// accepted
  202 SendResult202;
  unexpected SendResultUnexpected;
  other SendResultOther;
  dataOrThrow: void;
}

// GET /items
query fetch: FetchOperation -> FetchResult {
  /// ok
  200 FetchResult200;
  unexpected FetchResultUnexpected;
  other FetchResultOther;
  dataOrThrow: void;
}

// PUT /items
mutation new$: NewOperation -> NewResult {
  /// replaced
  204 NewResult204;
  unexpected NewResultUnexpected;
  other NewResultOther;
  dataOrThrow: void;
}

// GET /headers
query withHeaders$: WithHeadersOperation -> WithHeadersResult {
  /// ok
  200 WithHeadersResult200;
  unexpected WithHeadersResultUnexpected;
  other WithHeadersResultOther;
  dataOrThrow: void;
}
