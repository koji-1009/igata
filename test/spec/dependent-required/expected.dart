/// A key that requires a key no object has is not there, nor is a key that requires it.
class Chain {
  String? e;
  absent 'a';
  absent 'b';
  closed;
}

/// Where that key is required, there is no object.
typedef RequiredTrigger = Never;
