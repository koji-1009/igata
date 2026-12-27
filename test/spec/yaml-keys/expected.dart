/// So is a key with an anchor of its own.
class Codes {
  String? $404; // '404'
  String? $409; // '409'
  String? $300; // '300'
  String? $3004; // '3004'
  CodesRate? rate;
  String? kind;
  String get type => 'kind';
  /// A sequence is the text it is written as.
  String? aB; // '[a, b]'
}

enum CodesRate {
  $1_5(1.5),
  $2_5(2.5),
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
