/// a and note are evaluated where a starts with x.
typedef Rest = Object?;

/// The first member names what Rest evaluates, the second does not: there the keys left depend on Rest.
sealed class AllFirst { // oneOf
  AllFirstObject1,
  AllFirstObject2,
}

class AllFirstObject1 implements AllFirst {
  String get kind => 'all';
  String? a;
  String? note;
}

class AllFirstObject2 implements AllFirst {
  String get kind => 'some';
  IgataOmittable<Object?> a;
  IgataOmittable<Object?> note;
}

/// In whatever order the members are.
sealed class AllLast { // oneOf
  AllLastObject1,
  AllLastObject2,
}

class AllLastObject1 implements AllLast {
  String get kind => 'some';
  IgataOmittable<Object?> a;
  IgataOmittable<Object?> note;
}

class AllLastObject2 implements AllLast {
  String get kind => 'all';
  String? a;
  String? note;
}

/// The second item is evaluated where the first is 1.
typedef RestItems = Object?;

/// The first member has a second item anyway, the second does not.
typedef BothFirst = List<Object?>;

typedef BothLast = List<Object?>;
