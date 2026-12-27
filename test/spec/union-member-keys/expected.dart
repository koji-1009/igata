class Named implements Counts {
  String? name;
}

/// Named drops the other keys, which the first member keeps.
sealed class Counts { // anyOf
  CountsObject1,
  Named,
}

class CountsObject1 implements Counts {
  String? name;
  Map<String, int> additionalProperties;
}

/// So does a class the union is inside.
class Folder implements FolderParent {
  String? name;
  FolderParent? parent;
}

sealed class FolderParent { // anyOf
  FolderParentObject1,
  Folder,
}

class FolderParentObject1 implements FolderParent {
  String? name;
  Map<String, Folder> additionalProperties;
}

class Person implements Contact, PersonFirst {
  String? id;
  String? mail;
  String? phone;
}

/// Person holds the values of the last member, but the first is tried before it and drops their mail.
sealed class Contact { // anyOf
  ContactObject1,
  Person,
  ContactObject3,
}

class ContactObject1 implements Contact {
  String? id;
}

class ContactObject3 implements Contact {
  String? id;
  String? mail;
  closed;
}

/// Here Person is tried first.
sealed class PersonFirst { // anyOf
  Person,
  PersonFirstObject2,
}

class PersonFirstObject2 implements PersonFirst {
  String? id;
  int? age;
}
