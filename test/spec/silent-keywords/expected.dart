/// A keyword igata does not know says nothing in not.
typedef NotNamed = int;

/// Nor of the values listed.
enum Listed {
  $1(1),
}

/// Nor in if.
sealed class IfNamed { // oneOf
  IfNamedString,
  IfNamedInt(int),
}

enum IfNamedString implements IfNamed {
  a('a'),
}

/// Nor in contains.
///
/// Min items: `2`
class Strings(String item1, int item2);

/// Nor in a oneOf member: a is of both.
sealed class OneOfListed { // oneOf
  OneOfListedInt,
  OneOfListedString(String),
}

enum OneOfListedInt implements OneOfListed {
  $1(1),
}

/// A oneOf member that asks a key alone leaves out the key of the other: a keyword that identifies it asks nothing.
sealed class WithA { // oneOf
  WithAObject1,
  WithAObject2,
}

class WithAObject1 implements WithA {
  required String a;
  absent 'b';
}

class WithAObject2 implements WithA {
  required String b;
  absent 'a';
}

/// Nor does one that says how it is used, or what its content is.
sealed class Content { // oneOf
  ContentObject1,
  ContentObject2,
}

class ContentObject1 implements Content {
  required String a;
  absent 'b';
}

class ContentObject2 implements Content {
  required String b;
  absent 'a';
}

/// Both members admit every number: a not of strings asks nothing of them.
sealed class NotOther { // oneOf, or null
  NotOtherString(String),
  NotOtherObject2,
  NotOtherList(List<Object?>),
  NotOtherBool(bool),
}

class NotOtherObject2 implements NotOther {
  required Object? a;
}

/// Both admit every string, which the if of an object leaves as it is.
typedef IfMember = List<Object?>;

/// And whether the if admits it or not, where then and else both admit every one.
typedef IfLong = List<Object?>;

/// Not where a not leaves some of them out.
sealed class NotLong { // oneOf
  NotLongString(String),
  NotLongList(List<Object?>),
}

/// And the oneOf that one member of admits.
typedef OneInOne = List<Object?>;

/// Not one that two members of admit.
typedef TwoInOne = String;

/// Both admit every integer, as they would every number.
sealed class Counts { // oneOf
  CountsBool(bool),
  CountsList(List<Object?>),
}

/// No Dart type says the numbers without the integers.
sealed class Fractions { // oneOf
  FractionsBool(bool),
  FractionsString(String),
  FractionsNum(num),
}

/// A then that says which view has a property is read.
sealed class Note { // oneOf
  NoteObject1,
  NoteObject2,
}

class NoteObject1 implements Note {
  String get kind => 'draft';
  String? sentAt;
}

class NoteObject2 implements Note {
  String get kind => 'sent';
  String? sentAt;
}

/// A then that says which view has a property is read.
sealed class NoteInput { // oneOf
  NoteInputObject1,
  NoteInputObject2,
}

class NoteInputObject1 implements NoteInput {
  String get kind => 'draft';
}

class NoteInputObject2 implements NoteInput {
  String get kind => 'sent';
  String? sentAt;
}

/// A then that says only a format is not read.
class Contact {
  required ContactKind kind;
  String? to;
}

enum ContactKind {
  mail('mail'),
  sms('sms'),
}

/// One that says a double is.
sealed class Price { // oneOf
  PriceObject1,
  PriceObject2,
}

class PriceObject1 implements Price {
  String get unit => 'kilo';
  required double amount;
}

class PriceObject2 implements Price {
  String get unit => 'each';
  required num amount;
}

/// A keyword of strings asks nothing of the integers both members admit.
class LongName {
  required Object? a;
}
