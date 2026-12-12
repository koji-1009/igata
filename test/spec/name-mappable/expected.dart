/// Under dart_mappable a field may not take the name of the method beside its getter in the copy class.
class Thing {
  List<String>? call$; // 'call'
  String? other;
}

typedef ThingMapper2 = String;

typedef ThingMappable2 = String;

typedef ThingCopyWith2 = String;

typedef ThingValueCopy2 = String;

typedef Class2 = String;

typedef MappableClass2 = String;

typedef GenerateMethods2 = String;

typedef ClassMapperBase2 = String;

typedef MapperContainer2 = String;

typedef Field2 = String;

typedef MappableFields2 = String;

typedef DecodingData2 = String;

typedef ObjectCopyWith2 = String;

typedef ClassCopyWith2 = String;

typedef ClassCopyWithBase2 = String;

typedef ListCopyWith2 = String;

typedef MapCopyWith2 = String;

typedef CopyWithData2 = String;

typedef FieldCopyWithData2 = String;

typedef Then2 = String;

typedef Default = String;

enum Mode {
  call('call'),
}

// GET /things
query listThings: ListThingsOperation -> ListThingsResult {
  String? call; // query
  /// ok
  200 ListThingsResult200: Thing (application/json);
  unexpected ListThingsResultUnexpected;
  other ListThingsResultOther;
  dataOrThrow: Thing;
  dataOrNull: Thing?;
}
