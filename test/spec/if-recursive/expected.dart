sealed class Chain { // oneOf
  ChainObject1,
  ChainObject2,
}

class ChainObject1 implements Chain {
  required String name;
  required Chain next;
}

class ChainObject2 implements Chain {
  String? name;
  absent 'next';
}
