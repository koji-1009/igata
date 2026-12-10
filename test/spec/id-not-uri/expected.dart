/// An $id that is not a URI names no resource: the schema is read where it is.
typedef Name = String;

/// Nor does one with a malformed percent-encoding: its $refs resolve against the document.
class Malformed {
  Name? name;
}

/// A pointer into it reaches a schema whose $refs resolve against the document too.
class ThroughPointer {
  Name? name;
}
