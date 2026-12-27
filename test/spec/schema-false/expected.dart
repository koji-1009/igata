typedef Nothing = Never;

class NoExtras {
  String? a;
  absent 'gone';
}

class ClosedNoExtras {
  String? a;
  absent 'gone';
  closed;
}

/// A value two members of oneOf admit is in neither, so that no object has an owner.
class NoOwner {
  String? a;
  absent 'owner';
}

class NoOwnerAlone {
  Map<String, Object?> additionalProperties;
  absent 'owner';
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
