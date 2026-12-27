/// Min length: `2`
typedef Code = String;

/// Max length: `3`
typedef Short = Code;

/// What no Dart type says beside a $ref leaves out the values listed beside a $ref to that.
enum Listed {
  ab('ab'),
}

typedef Tags = List<String>;

/// Min items: `1`
typedef SomeTags = Tags;

/// So for the lengths of a list.
enum ListedTags {
  value1(<Object?>['a']),
}

sealed class Either { // anyOf
  EitherString(String),
  EitherInt(int),
}

/// Minimum: `3`
/// Max length: `2`
typedef Bounded = Either;

/// And for each member of a union.
enum ListedEither {
  ab('ab'),
  $5(5),
}

class User {
  String? code;
}

typedef ShortUser = User;

/// And for a property.
class ListedUser {
  ListedUserCode? code;
}

enum ListedUserCode {
  ab('ab'),
}

/// Min properties: `2`
typedef AtLeastTwo = User;

/// Two keys at least of the two there are.
class Both {
  required String name;
  required String code;
  closed;
}

class Card implements Payment {
  String? number;
  String? note;
}

class Bank implements Payment {
  String? iban;
  String? note;
}

sealed class Payment { // anyOf
  Card,
  Bank,
}

/// Min properties: `1`
typedef Filled = Payment;

/// A union met with itself has its members, not each with the others.
///
/// Max properties: `5`
sealed class Noted { // anyOf
  NotedObject1,
  NotedObject2,
}

class NotedObject1 implements Noted {
  String? number;
  required String note;
}

class NotedObject2 implements Noted {
  String? iban;
  required String note;
}

/// The nickname.
///
/// Max length: `9`
typedef Nick = String?;

class Profile {
  /// Min length: `2`
  IgataOmittable<Nick> nick;
}
