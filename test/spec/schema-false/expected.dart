typedef Nothing = Never;

class NoExtras {
  String? a;
  absent 'gone';
}

class ClosedNoExtras {
  String? a;
  closed;
}

/// A key it requires that admits no value: no value is of it.
class Impossible {
  required Never a;
  String? b;
}

class ImpossibleRef {
  required Nothing a;
  String? b;
}
