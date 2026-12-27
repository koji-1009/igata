/// Settings
class Account {
  String? id;
  AccountSettingsTheme? theme;
  AccountSettingsThemeOrString? font;
  AccountMode? mode;
  AccountCover? cover;
  AccountFrame? frame;
  Look? look;
  History? history;
  AccountSettingsCover? print;
}

class AccountSettingsTheme implements AccountSettingsThemeOrString {
  AccountSettingsThemeAccent? accent;
}

enum AccountSettingsThemeAccent {
  red('red'),
  blue('blue'),
}

sealed class AccountSettingsThemeOrString { // oneOf
  AccountSettingsTheme,
  AccountSettingsThemeOrStringString(String),
}

enum AccountMode {
  light('light'),
  dark('dark'),
}

class AccountCover implements Look, AccountCoverOrString {
  String? url;
}

class AccountFrame {
  int? rev;
  int? width;
}

sealed class Look { // oneOf
  AccountCover,
  LookAccountCoverList(List<AccountCover>),
}

class History {
  AccountCoverOrString? last;
}

sealed class AccountCoverOrString { // oneOf
  AccountCover,
  AccountCoverOrStringString(String),
}

class AccountSettingsCover {
  int? pages;
}

/// Settings
class AccountInput {
  AccountSettingsTheme? theme;
  AccountSettingsThemeOrString? font;
  AccountInputMode? mode;
  AccountCover? cover;
  AccountFrameInput? frame;
  Look? look;
  History? history;
  AccountSettingsCover? print;
}

enum AccountInputMode {
  light('light'),
  dark('dark'),
}

class AccountFrameInput {
  int? width;
}

/// Layout
class Page {
  PageLayoutGridOrString? grid;
  String? note;
  PageMargin? margin;
  PageScale? scale;
}

sealed class PageLayoutGridOrString { // oneOf
  PageLayoutGrid,
  PageLayoutGridOrStringString(String),
}

class PageLayout {
  PageLayoutGrid? grid;
}

class PageLayoutGrid implements PageLayoutGridOrString {
  int? columns;
}

class PageMargin {
  int? left;
}

sealed class PageScale { // oneOf
  PageScaleObject1,
  PageScaleObject2,
}

class PageScaleObject1 implements PageScale {
  /// Minimum: `1`
  int? by;
}

class PageScaleObject2 implements PageScale {
  /// Maximum: `9`
  int? by;
}

typedef PageLayoutMargin = int;

class Person {
  String? name;
  String? email;
}

typedef Owner = Person;

/// Node
class Tree implements TreeOrString {
  TreeOrString? child;
  String? label;
}

sealed class TreeOrString { // oneOf
  Tree,
  TreeOrStringString(String),
}

class Menu {
  MenuEntry2? entry;
}

class MenuEntry2 {
  String? label;
  MenuEntry2? sub;
}

typedef MenuEntry = int;

class Ticket {
  TicketPrice2? price;
}

sealed class TicketPrice2 { // oneOf
  TicketPrice2Fixed,
  TicketPrice2Object2,
}

/// Fixed
class TicketPrice2Fixed implements TicketPrice2 {
  required int amount;
}

class TicketPrice2Object2 implements TicketPrice2 {
  required num rate;
}

typedef TicketPrice = int;

class Step {
  Plan? plan;
}

class Plan {
  Step? step;
  PlanMode? mode;
}

enum PlanMode {
  walk('walk'),
  ride('ride'),
}

class AuthorObject1 {
  String? pen;
}

class Writer implements Signer, SignerInput {
  String? pen;
}

typedef Author = Writer;

class Book {
  AuthorObject1? by;
}

sealed class Signer { // anyOf
  Writer,
  Robot,
}

class Robot implements Signer {
  String? id;
  required String model;
}

sealed class SignerInput { // anyOf
  Writer,
  RobotInput,
}

class RobotInput implements SignerInput {
  required String model;
}

/// Min items: `2`
class RouteList1(List<String> item1, int item2);

/// Min items: `2`
class Leg(List<String> item1, int item2);

typedef Route = Leg;

class Trip {
  RouteList1? first;
}

class Image {
  String? url;
  int? width;
}

typedef Cover = Image;

sealed class Label { // anyOf
  LabelObject1,
  LabelObject2,
}

class LabelObject1 implements Label {
  String? text;
  String? color;
}

class LabelObject2 implements Label {
  String? text;
  String? id;
  closed;
}

typedef LabelInput = LabelObject1;

/// Cell
class RowItem {
  String? id;
  String? text;
}

typedef Row = List<RowItem>;

/// Cell
class RowItemInput {
  String? text;
}

typedef RowInput = List<RowItemInput>;

class Turn(TurnItem1 item1, Robot item2);

enum TurnItem1 {
  left('left'),
  right('right'),
}

class TurnInput(TurnInputItem1 item1, RobotInput item2);

enum TurnInputItem1 {
  left('left'),
  right('right'),
}

class Parcel {
  int? weight;
}

class ParcelInput {
  int? weight;
  StampInput? stamp;
  SealInput? seal;
}

class Stamp {
  String? text;
  IgataOmittable<Object?> by;
  StampColor? color;
}

enum StampColor {
  red('red'),
  blue('blue'),
}

typedef StampInput = Stamp;

sealed class Seal { // anyOf
  SealObject1,
  SealObject2,
}

class SealObject1 implements Seal {
  String? text;
  SealObject1Color? color;
}

enum SealObject1Color {
  red('red'),
  blue('blue'),
}

class SealObject2 implements Seal {
  String? text;
  String? id;
  closed;
}

typedef SealInput = SealObject1;
