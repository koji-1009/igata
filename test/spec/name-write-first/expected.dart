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

/// The mode in its lock is in the write view alone here, but Entry has it in the read view.
class Gate {
  bool? open;
}

/// The mode in its lock is in the write view alone here, but Entry has it in the read view.
class GateInput {
  bool? open;
  GateInputLock? lock;
}

class GateInputLock {
  EntryMode? mode;
}

enum EntryMode {
  pin('pin'),
  card('card'),
}

class Entry {
  EntryMode? mode;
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

sealed class PaymentInput { // oneOf
  PaymentCardInput,
  PaymentBank,
}

/// Card
class PaymentCardInput implements PaymentInput {
  required String number;
}

/// Bank
class PaymentBank implements PaymentInput, Payment {
  required String iban;
}

sealed class Payment { // oneOf
  PaymentCard,
  PaymentBank,
}

/// Card
class PaymentCard implements Payment {
  String? id;
  required String number;
}

class MenuItemInput {
  MenuInput? children;
}

typedef MenuInput = List<MenuItemInput>;

class MenuItem {
  String? id;
  Menu? children;
}

typedef Menu = List<MenuItem>;

class AddTagsRequestItem {
  String? word;
}

class AddTagsResponse200Item {
  String? id;
  String? word;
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

// POST /payments
mutation pay: PayOperation -> PayResult {
  PaymentInput? body; // application/json
  /// The payment
  200 PayResult200: Payment (application/json);
  unexpected PayResultUnexpected;
  other PayResultOther;
  future PayResultFuture;
  dataOrThrow: Payment;
  dataOrNull: Payment?;
}

// POST /menus
mutation addMenu: AddMenuOperation -> AddMenuResult {
  MenuInput? body; // application/json
  /// The menu
  200 AddMenuResult200: Menu (application/json);
  unexpected AddMenuResultUnexpected;
  other AddMenuResultOther;
  future AddMenuResultFuture;
  dataOrThrow: Menu;
  dataOrNull: Menu?;
}

// POST /tags
mutation addTags: AddTagsOperation -> AddTagsResult {
  List<AddTagsRequestItem>? body; // application/json
  /// The tags
  200 AddTagsResult200: List<AddTagsResponse200Item> (application/json);
  unexpected AddTagsResultUnexpected;
  other AddTagsResultOther;
  future AddTagsResultFuture;
  dataOrThrow: List<AddTagsResponse200Item>;
  dataOrNull: List<AddTagsResponse200Item>?;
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
