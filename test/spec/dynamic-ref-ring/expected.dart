class Folder {
  String? name;
  File? first;
}

class File {
  String? name;
  Folder? first;
}

class Sized {
  int? size;
  Counted? first;
}

class Counted {
  int? count;
  Sized? first;
}

class Link {
  Link? to;
}

/// Two rings through resources, met: the schemas inside are the same each time around.
class SizedFolder {
  String? name;
  SizedFolderFirst? first;
  int? size;
}

class SizedFolderFirst {
  String? name;
  SizedFolderFirstFirst? first;
  int? count;
}

class SizedFolderFirstFirst {
  String? name;
  SizedFolderFirst? first;
  int? size;
}
