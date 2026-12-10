class User implements UserOrString {
  required int id;
}

typedef MaybeUser = User;

class Holder {
  User? owner;
  UserOrString? either;
}

sealed class UserOrString { // oneOf
  User,
  UserOrStringString(String),
}
