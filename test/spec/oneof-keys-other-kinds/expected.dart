/// null is of the first member alone, which no object is of: the class is closed to phone.
class Email { // or null
  required String email;
  absent 'phone';
  closed;
}

/// So is a string.
sealed class EmailOrText { // oneOf
  EmailOrTextString(String),
  EmailOrTextObject2,
}

class EmailOrTextObject2 implements EmailOrText {
  required String email;
  absent 'phone';
  closed;
}

/// Where each member passes null, it is of two.
class Neither {
  required String email;
  closed;
}

/// Of the values listed, the objects are of both members, and none is of the first alone.
enum Listed {
  none('none'),
}

sealed class Rows { // oneOf, or null
  RowsObject1,
  RowsStringList(List<String>),
}

class RowsObject1 implements Rows {
  String? k;
}

/// Beside one $ref, its lists and null are of both members.
sealed class OfRows { // oneOf
  OfRowsObject1,
  OfRowsObject2,
}

class OfRowsObject1 implements OfRows {
  String? k;
  required Object? a;
  absent 'b';
}

class OfRowsObject2 implements OfRows {
  String? k;
  required Object? b;
  absent 'a';
}

class Holder {
  required Email? email;
  required Neither neither;
}
