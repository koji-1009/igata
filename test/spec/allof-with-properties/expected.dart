class Base {
  required String id;
}

class Named {
  required String name;
  Map<String, String>? labels;
  required String id;
}

enum Status {
  inProgress('in_progress'),
  completed('completed'),
}

class Call {
  Status? status;
}

class CallResource {
  Status? status;
  required String id;
}
