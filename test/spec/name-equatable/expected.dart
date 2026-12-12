/// Under equatable a field may not take the name of a member of Equatable.
class Thing {
  String? props$; // 'props'
  bool? stringify$; // 'stringify'
  String? name;
}

typedef Equatable2 = String;

typedef EquatableConfig2 = String;

enum Mode {
  props('props'),
  stringify('stringify'),
}
