sealed class Job { // oneOf
  JobObject1,
  JobObject2,
}

class JobObject1 implements Job {
  String get type => 'build';
  required Step step;
  required String target;
}

class Step {
  required Action action;
}

/// The then adds nothing, also where this is read from the Job it refers to.
class Action {
  required ActionName name;
  Job? job;
}

enum ActionName {
  run('run'),
  wait('wait'),
}

class JobObject2 implements Job {
  String get type => 'deploy';
  required Step step;
  required String host;
}

/// The side of an if that another if leaves no value is none.
sealed class Transfer { // oneOf
  TransferObject1,
  TransferObject2,
}

class TransferObject1 implements Transfer {
  String get type => 'bank';
  required String iban;
}

class TransferObject2 implements Transfer {
  String get type => 'card';
  required String number;
}
