class IfIgnoredBefore {
  String? kind;
  IgataOmittable<Object?> x;
}

sealed class IfRead { // oneOf
  IfReadObject1,
  IfReadObject2,
}

class IfReadObject1 implements IfRead {
  String get kind => 'a';
  required String x;
}

class IfReadObject2 implements IfRead {
  String get kind => 'b';
}

sealed class IfReadFirst { // oneOf
  IfReadFirstObject1,
  IfReadFirstObject2,
}

class IfReadFirstObject1 implements IfReadFirst {
  String get kind => 'a';
  required String x;
}

class IfReadFirstObject2 implements IfReadFirst {
  String get kind => 'b';
}

class IfIgnoredAfter {
  String? kind;
  IgataOmittable<Object?> x;
}

class ElseIgnoredBefore {
  String? kind;
  required String code;
}

class ElseRead {
  String get kind => 'new';
  required String code;
}

class ElseReadFirst {
  String get kind => 'new';
  required String code;
}

class ElseIgnoredAfter {
  String? kind;
  required String code;
}

class NotIgnoredBefore {
  String? size;
}

class NotRead {
  String get size => 'm';
}

class NotReadFirst {
  String get size => 'm';
}

class NotIgnoredAfter {
  String? size;
}

class ReadByBoth {
  String get size => 'm';
}

class ReadByTwo {
  String get size => 's';
}
