class Base {
  String? id;
}

/// Each key of dependentRequired doubles the cases: a10 would make them 1024, so it is not read, with a note; those of a1 to a9 are a class without them and one with b. Nor is the schema of a11, but for the key it declares.
sealed class Dependent { // anyOf
  DependentObject1,
  DependentObject2,
}

class DependentObject1 implements Dependent {
  String? a10;
  String? b;
  String? id;
  IgataOmittable<Object?> c;
  absent 'a1';
  absent 'a2';
  absent 'a3';
  absent 'a4';
  absent 'a5';
  absent 'a6';
  absent 'a7';
  absent 'a8';
  absent 'a9';
}

class DependentObject2 implements Dependent {
  String? a1;
  String? a2;
  String? a3;
  String? a4;
  String? a5;
  String? a6;
  String? a7;
  String? a8;
  String? a9;
  String? a10;
  required String b;
  String? id;
  IgataOmittable<Object?> c;
}
