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

class Holder {
  required Email? email;
  required Neither neither;
}
