/// What a $dynamicRef to entry reaches: in it, another one reaches the value of the outermost resource.
class Entry {
  Key? key;
}

class Key {
  String? value;
}

typedef AnyEntry = String;

class Page {
  Entry? entry;
}

class Counted {
  CountedPage? page;
}

class CountedPage {
  CountedPageEntry? entry;
}

class CountedPageEntry {
  CountedPageEntryKey? key;
}

class CountedPageEntryKey {
  int? value;
}
