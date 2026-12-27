/// So is a key with an anchor of its own.
class Codes {
  String? $404; // '404'
  String? $409; // '409'
  String? kind;
  String get type => 'kind';
  /// A sequence is the text it is written as.
  String? aB; // '[a, b]'
}

// GET /users
query getUsers: GetUsersOperation -> GetUsersResult {
  /// An alias as a key is the text of the node it names.
  200 GetUsersResult200;
  unexpected GetUsersResultUnexpected;
  other GetUsersResultOther;
  future GetUsersResultFuture;
  dataOrThrow: void;
}
