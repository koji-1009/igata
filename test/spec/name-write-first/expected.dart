class User {
  String? name;
}

class UserInput {
  String? name;
  LoginInput? login;
}

/// User reaches its write view first.
class LoginInput {
  LoginDeviceInput? device;
}

class LoginDeviceInput {
  LoginDeviceOs? os;
}

/// User reaches its write view first.
class Login {
  LoginDevice? device;
}

class LoginDevice {
  String? id;
  LoginDeviceOs? os;
}

enum LoginDeviceOs {
  ios('ios'),
  android('android'),
}

/// Reaches the writeOnly properties of Staff first: they are named after Staff.
class Admin {
  int? level;
  String? name;
}

/// Reaches the writeOnly properties of Staff first: they are named after Staff.
class AdminInput {
  int? level;
  String? name;
  StaffInputRole? role;
  StaffInputKey? key;
}

class Staff {
  String? name;
}

class StaffInput {
  String? name;
  StaffInputRole? role;
  StaffInputKey? key;
}

enum StaffInputRole {
  cook('cook'),
  clerk('clerk'),
}

class StaffInputKey {
  String? code;
}

class PartInput {
  List<PartSizesItem>? sizes;
  PartMakerInput? maker;
}

class PartSizesItem {
  int? width;
}

class PartMakerInput {
  String? name;
}

class Part {
  int? rev;
  List<PartSizesItem>? sizes;
  PartMaker? maker;
}

class PartMaker {
  String? id;
  String? name;
}

class ItemInput {
  ItemSize? size;
  ItemMakerInput? maker;
}

class ItemSize {
  int? width;
}

class ItemMakerInput {
  String? name;
}

class Item {
  int? rev;
  ItemSize? size;
  ItemMaker? maker;
}

class ItemMaker {
  String? id;
  String? name;
}

/// The body of an operation is named after it, whatever its read view is named.
class AddNoteRequest {
  AddNoteRequestPlace? place;
  AddNoteRequestBy? by;
}

class AddNoteRequestPlace {
  int? page;
}

class AddNoteRequestBy {
  String? name;
}

/// The body of an operation is named after it, whatever its read view is named.
class Schema {
  int? rev;
  AddNoteRequestPlace? place;
  SchemaBy? by;
}

class SchemaBy {
  String? id;
  String? name;
}

// POST /parts
mutation addPart: AddPartOperation -> AddPartResult {
  PartInput? body; // application/json
  /// The part
  200 AddPartResult200: Part (application/json);
  unexpected AddPartResultUnexpected;
  other AddPartResultOther;
  future AddPartResultFuture;
  dataOrThrow: Part;
  dataOrNull: Part?;
}

// POST /items
mutation addItem: AddItemOperation -> AddItemResult {
  ItemInput? body; // application/json
  /// The item
  200 AddItemResult200: Item (application/json);
  unexpected AddItemResultUnexpected;
  other AddItemResultOther;
  future AddItemResultFuture;
  dataOrThrow: Item;
  dataOrNull: Item?;
}

// POST /notes
mutation addNote: AddNoteOperation -> AddNoteResult {
  AddNoteRequest? body; // application/json
  /// The note
  200 AddNoteResult200: Schema (application/json);
  unexpected AddNoteResultUnexpected;
  other AddNoteResultOther;
  future AddNoteResultFuture;
  dataOrThrow: Schema;
  dataOrNull: Schema?;
}
