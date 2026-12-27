/// Reaches Two through One, whose value it is read with: from Two, whose value is outermost there, it is another type.
class Holder {
  One? one;
}

class One {
  OneTwo? two;
}

class OneTwo {
  String? v;
  Holder? holder;
}

class Two {
  int? v;
  TwoHolder? holder;
}

class TwoHolder {
  TwoHolderOne? one;
}

class TwoHolderOne {
  Two? two;
}

/// So it is where a JSON Pointer reaches the resource.
class Named {
  NamedBase? base;
}

class NamedBase {
  String? v;
  Named? named;
}

class Base {
  int? v;
  BaseNamed? named;
}

class BaseNamed {
  Base? base;
}
