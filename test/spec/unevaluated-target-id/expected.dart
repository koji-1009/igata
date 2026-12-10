class Inner {
  String? b;
}

/// Its $ref resolves against its own $id.
class Base {
  String? a;
  String? b;
}

/// Reached by a pointer, Base is still its own resource: it evaluates a, and b through its $ref.
class Beside {
  required String a;
  required String b;
  closed;
}

/// The same through $dynamicRef.
class DynamicBeside {
  required String a;
  required String b;
  closed;
}

/// An allOf member with $id is a resource too: its $ref reaches Inner, which evaluates b.
class Member {
  required String b;
  closed;
}

/// The schema the member is a member of names a, and b through Base's $ref.
class Around {
  String? c;
  closed;
}
