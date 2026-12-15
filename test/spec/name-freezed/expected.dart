/// Under freezed a field may not take a name freezed's code for its class declares or reads.
class Thing {
  String? other;
  String? freezed$; // 'freezed'
  String? pragma$; // 'pragma'
  Detail? call$; // 'call'
  Detail? useResult$; // 'useResult'
}

class Detail {
  String? k;
}

/// Under freezed a field keeps a name its library imports, which toJson reads through this.
class Imported {
  Detail? required;
  required bool deprecated;
  String? experimental;
}

typedef ThingPatterns2 = String;

typedef ThingCopyWith2 = String;

typedef ThingCopyWithImpl2 = String;

typedef Freezed2 = String;

typedef Default2 = String;

typedef JsonKey2 = String;

typedef DeepCollectionEquality2 = String;

typedef EqualUnmodifiableListView2 = String;

typedef EqualUnmodifiableMapView2 = String;

typedef TResult2 = String;

typedef Field = String;

enum Mode {
  other('other'),
  freezed('freezed'),
}

// GET /things/{other}
query getThing: GetThingOperation -> GetThingResult {
  required String other; // path
  String? freezed; // query
  /// ok
  200 GetThingResult200: Thing (application/json);
  unexpected GetThingResultUnexpected;
  other GetThingResultOther;
  future GetThingResultFuture;
  dataOrThrow: Thing;
  dataOrNull: Thing?;
}
