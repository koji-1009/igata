/// A YAML alias is one schema in two allOf groups; the inner group does not end what the outer one leaves out of the view.
class Aliased {
  required String id;
  AliasedInner? inner;
}

class AliasedInner {
  required Object? id;
}

/// A YAML alias is one schema in two allOf groups; the inner group does not end what the outer one leaves out of the view.
class AliasedInput {
  AliasedInner? inner;
}

/// The same schema without the alias.
class SpelledOut {
  required String id;
  SpelledOutInner? inner;
}

class SpelledOutInner {
  required Object? id;
}

/// The same schema without the alias.
class SpelledOutInput {
  SpelledOutInner? inner;
}
