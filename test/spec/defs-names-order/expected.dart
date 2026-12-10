/// allOf meets the references: n holds both nodes at once, a class of X's own that refers to itself.
class X {
  XN? n;
}

class XN {
  num? b;
  XN? next;
  String? a;
}

/// A schema in a component's $defs is named in that component, after the property that reaches it: AN.
class A {
  AN? n;
}

class AN {
  String? a;
  AN? next;
}

/// So B's is BN: nothing is numbered.
class B {
  BN? n;
}

class BN {
  num? b;
  BN? next;
}
