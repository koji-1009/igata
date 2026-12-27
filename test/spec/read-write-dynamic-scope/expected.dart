/// A page of any items is sent as it is read.
class Page {
  required List<Object?> data;
}

/// Its data is sent as it is read, though the page is not.
class TagPage {
  String? etag;
  required List<String> data;
}

/// Its data is sent as it is read, though the page is not.
class TagPageInput {
  required List<String> data;
}

class Person {
  String? id;
  String? name;
}

class PersonInput {
  String? name;
}

/// The same data, read through this resource, has items without id where it is sent.
class PersonPage {
  required List<Person> data;
}

/// The same data, read through this resource, has items without id where it is sent.
class PersonPageInput {
  required List<PersonInput> data;
}

// PUT /people
mutation putPeople: PutPeopleOperation -> PutPeopleResult {
  required PersonPageInput body; // application/json
  /// done
  204 PutPeopleResult204;
  unexpected PutPeopleResultUnexpected;
  other PutPeopleResultOther;
  future PutPeopleResultFuture;
  dataOrThrow: void;
}
