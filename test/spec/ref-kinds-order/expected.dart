sealed class Event { // oneOf
  EventObject1,
  EventString(String),
}

class EventObject1 implements Event {
  required String id;
}

/// A bound of the strings alone, which adds nothing to the type.
typedef Named = Event;

/// Its kinds again, in another order.
typedef Restated = Event;

class Owner implements OwnerOrId, Subject {
  String? name;
}

sealed class OwnerOrId { // oneOf
  Owner,
  OwnerOrIdString(String),
}

sealed class Value { // oneOf
  ValueInt(int),
  ValueString(String),
  ValueStringList(List<String>),
}

/// Of three kinds, the if tells two from one.
typedef NamedValue = Value;

class Group implements Subject, AnySubject {
  required int members;
}

sealed class Subject { // oneOf
  Owner,
  Group,
  SubjectString(String),
}

/// Two of its members are of one kind.
typedef NamedSubject = Subject;

sealed class AnySubject { // anyOf
  Group,
  AnySubjectString(String),
}

/// An anyOf of kinds told apart is its oneOf.
typedef NamedAnySubject = AnySubject;

/// The items are alike, in another order: the bound of one is not that of both.
class Pairs(PairsItem1 item1);

sealed class PairsItem1 { // oneOf
  PairsItem1Object1,
  PairsItem1String(String),
}

class PairsItem1Object1 implements PairsItem1 {
  String? a;
}

/// So of a union written out, in a property too.
class Account {
  OwnerOrId? owner;
}
