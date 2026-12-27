/// Base's again is one type, read through Middle too: neither Middle's unused anchor nor what is not read in Base, which reaches nothing, tells the two apart.
class Outer {
  OuterDirect? direct;
  OuterThrough? through;
}

class OuterDirect {
  int? count;
  OuterDirectAgain? again;
}

class Base {
  String? count;
  Base? again;
}

class OuterDirectAgain {
  int? count;
  OuterDirectAgain? again;
}

class OuterThrough {
  OuterThroughBase? base;
}

class Middle {
  Base? base;
}

class OuterThroughBase {
  int? count;
  OuterDirectAgain? again;
}
