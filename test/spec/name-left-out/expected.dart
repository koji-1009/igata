/// The member titled Settings is left out, so its class takes no name: the settings of the one left are AccountSettings.
class Account {
  String? note;
  AccountSettings? settings;
}

class AccountSettings {
  int? size;
}

class StockInfoItemTag {
  String? code;
}

/// The list titled Info is left out, and the class of its items with it: StockInfo's items are StockInfoItem. So they are though Label refers to the tag of those left out, which is named after them.
typedef Stock = List<Object?>;

class StockInfoItem {
  int? count;
}

typedef StockInfo = List<StockInfoItem>;

class Label {
  StockInfoItemTag? tag;
}

/// The class with a union of two objects alike is left out, so nothing decodes that union: no warning.
typedef Order = Map<String, Object?>;

/// The member titled Named is left out of what is read, which has no code, not of what is sent. With no read view declared, its write view is named after where it is.
sealed class Entry { // anyOf
  EntryObject1,
  EntryString(String),
}

class EntryObject1 implements Entry, EntryInput {
  String? id;
  String? name;
}

/// The member titled Named is left out of what is read, which has no code, not of what is sent. With no read view declared, its write view is named after where it is.
sealed class EntryInput { // anyOf
  EntryObject1,
  EntryInputNamed,
  EntryInputString(String),
}

/// Named
class EntryInputNamed implements EntryInput {
  required String id;
  String? name;
  String? code;
}

class GetPartsResponse200 {
  GetPartsResponse200First? first;
}

/// Reached first by its $anchor, it is named after where that is, also where its union is left with it.
class GetPartsResponse200First {
  String? note;
  GetPartsResponse200FirstFrame? frame;
}

class GetPartsResponse200FirstFrame {
  int? width;
}

/// Only sent, it is declared as ItemInput alone, and Item is its name all the same.
class ItemInput {
  String? name;
}

class Item2 {
  int? size;
}

// GET /parts
query getParts: GetPartsOperation -> GetPartsResult {
  /// Parts
  200 GetPartsResult200: GetPartsResponse200 (application/json);
  unexpected GetPartsResultUnexpected;
  other GetPartsResultOther;
  future GetPartsResultFuture;
  dataOrThrow: GetPartsResponse200;
  dataOrNull: GetPartsResponse200?;
}

// POST /items
mutation addItem: AddItemOperation -> AddItemResult {
  ItemInput? body; // application/json
  /// The item before it
  200 AddItemResult200: Item2 (application/json);
  unexpected AddItemResultUnexpected;
  other AddItemResultOther;
  future AddItemResultFuture;
  dataOrThrow: Item2;
  dataOrNull: Item2?;
}

// GET /part
query getPart: GetPartOperation -> GetPartResult {
  /// A part
  200 GetPartResult200: GetPartsResponse200First (application/json);
  unexpected GetPartResultUnexpected;
  other GetPartResultOther;
  future GetPartResultFuture;
  dataOrThrow: GetPartsResponse200First;
  dataOrNull: GetPartsResponse200First?;
}
