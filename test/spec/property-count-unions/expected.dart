/// Both bounds: for each two keys maxProperties leaves room for, a class requiring each of them, the third absent.
///
/// Min properties: `1`
/// Max properties: `2`
sealed class Between { // anyOf
  BetweenObject1,
  BetweenObject2,
  BetweenObject3,
  BetweenObject4,
  BetweenObject5,
  BetweenObject6,
}

class BetweenObject1 implements Between {
  required String a;
  String? b;
  absent 'c';
  closed;
}

class BetweenObject2 implements Between {
  String? a;
  required String b;
  absent 'c';
  closed;
}

class BetweenObject3 implements Between {
  required String a;
  String? c;
  absent 'b';
  closed;
}

class BetweenObject4 implements Between {
  String? a;
  required String c;
  absent 'b';
  closed;
}

class BetweenObject5 implements Between {
  required String b;
  String? c;
  absent 'a';
  closed;
}

class BetweenObject6 implements Between {
  String? b;
  required String c;
  absent 'a';
  closed;
}

/// null passes the counts, which ask only of objects.
///
/// Min properties: `1`
sealed class OrNull { // anyOf, or null
  OrNullObject1,
  OrNullObject2,
}

class OrNullObject1 implements OrNull {
  required String a;
  String? b;
  closed;
}

class OrNullObject2 implements OrNull {
  String? a;
  required String b;
  closed;
}

/// The keys propertyNames lists count too.
///
/// Max properties: `1`
sealed class Listed { // anyOf
  ListedObject1,
  ListedObject2,
}

class ListedObject1 implements Listed {
  String? a;
  absent 'b';
  closed;
}

class ListedObject2 implements Listed {
  String? b;
  absent 'a';
  closed;
}

/// A key a view leaves out is not counted in it: id is not sent, so a request has a name or an email.
///
/// Min properties: `1`
sealed class Account { // anyOf
  AccountObject1,
  AccountObject2,
  AccountObject3,
}

class AccountObject1 implements Account {
  required String id;
  String? name;
  String? email;
  closed;
}

class AccountObject2 implements Account {
  String? id;
  required String name;
  String? email;
  closed;
}

class AccountObject3 implements Account {
  String? id;
  String? name;
  required String email;
  closed;
}

/// A key a view leaves out is not counted in it: id is not sent, so a request has a name or an email.
///
/// Min properties: `1`
sealed class AccountInput { // anyOf
  AccountInputObject1,
  AccountInputObject2,
}

class AccountInputObject1 implements AccountInput {
  required String name;
  String? email;
  closed to 'id', 'name', 'email';
}

class AccountInputObject2 implements AccountInput {
  String? name;
  required String email;
  closed to 'id', 'name', 'email';
}

// POST /accounts
mutation createAccount: CreateAccountOperation -> CreateAccountResult {
  AccountInput? body; // application/json
  /// ok
  200 CreateAccountResult200: Account (application/json);
  unexpected CreateAccountResultUnexpected;
  other CreateAccountResultOther;
  future CreateAccountResultFuture;
  dataOrThrow: Account;
  dataOrNull: Account?;
}
