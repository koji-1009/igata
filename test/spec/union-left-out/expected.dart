class Person {
  required String name;
}

class Robot {
  required String model;
}

/// The second member's map holds the objects of the first, whose union nothing is of then: Person and Robot implement none.
typedef Order = Map<String, Object?>;
