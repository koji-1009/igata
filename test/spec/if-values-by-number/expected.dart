/// if compares numbers by value: its const 1.0 admits the enum's 1 and rejects 2: a class where code is 1 or absent, and one where it is 2.
sealed class Status { // oneOf
  StatusObject1,
  StatusObject2,
}

class StatusObject1 implements Status {
  StatusObject1Code? code;
  required Object? detail;
}

enum StatusObject1Code {
  $1(1),
}

class StatusObject2 implements Status {
  int get code => 2;
}
