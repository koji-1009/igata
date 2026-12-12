class Lookup {
  String? id;
  String? name;
}

/// Each member evaluates id and name through Lookup, the second one too: { name } matches it.
sealed class ByIdOrName { // oneOf
  ByIdOrNameObject1,
  ByIdOrNameObject2,
}

class ByIdOrNameObject1 implements ByIdOrName {
  required String id;
  absent 'name';
  closed;
}

class ByIdOrNameObject2 implements ByIdOrName {
  required String name;
  absent 'id';
  closed;
}

/// The same through $dynamicRef.
sealed class DynamicByIdOrName { // oneOf
  DynamicByIdOrNameObject1,
  DynamicByIdOrNameObject2,
}

class DynamicByIdOrNameObject1 implements DynamicByIdOrName {
  required String id;
  absent 'name';
  closed;
}

class DynamicByIdOrNameObject2 implements DynamicByIdOrName {
  required String name;
  absent 'id';
  closed;
}
