class Cat {
  String? kind;
}

class Card {
  required String number;
}

class Bank {
  required String iban;
}

/// unevaluatedProperties: true admits every key: each class keeps the others in a map.
sealed class OpenEither { // oneOf
  OpenEitherObject1,
  OpenEitherObject2,
}

class OpenEitherObject1 implements OpenEither {
  required String number;
  Map<String, Object?> additionalProperties;
}

class OpenEitherObject2 implements OpenEither {
  required String iban;
  Map<String, Object?> additionalProperties;
}

/// So beside an if / then / else whose else is read for every value, with a warning.
sealed class OpenUndecided { // anyOf
  OpenUndecidedObject1,
  OpenUndecidedObject2,
}

class OpenUndecidedObject1 implements OpenUndecided {
  OpenUndecidedObject1Kind? kind;
  String? x;
  Map<String, Object?> additionalProperties;
}

enum OpenUndecidedObject1Kind {
  a('a'),
}

class OpenUndecidedObject2 implements OpenUndecided {
  String? kind;
  String? y;
  Map<String, Object?> additionalProperties;
}

typedef Point = List<Object?>;

typedef Label = List<Object?>;

/// unevaluatedItems types the items past those the members evaluate: they differ by position, so `List<Object?>`, with a note.
typedef Row = List<Object?>;

/// allOf and $ref evaluate their properties: the class keeps them all, closed by unevaluatedProperties.
class Extends {
  String? a;
  String? kind;
  closed;
}

/// A key nothing evaluates is not admitted, even required.
typedef Outside = Never;

/// A oneOf member's properties are evaluated where it is the member that matches.
sealed class Either { // oneOf
  EitherObject1,
  EitherObject2,
}

class EitherObject1 implements Either {
  required String number;
  closed;
}

class EitherObject2 implements Either {
  required String iban;
  closed;
}

/// A schema types the keys nothing else evaluates; non-objects pass it.
sealed class Typed { // anyOf
  TypedObject1,
  TypedString(String),
}

class TypedObject1 implements Typed {
  String? a;
  String? b;
  Map<String, int> additionalProperties;
}

/// if and then evaluate where if admits the value, else where it does not: a class each, closed to the keys it evaluates.
sealed class Conditional { // oneOf
  ConditionalObject1,
  ConditionalObject2,
}

class ConditionalObject1 implements Conditional {
  ConditionalObject1Kind? kind;
  String? x;
  closed;
}

enum ConditionalObject1Kind {
  a('a'),
}

class ConditionalObject2 implements Conditional {
  String get kind => 'b';
  String? y;
  closed;
}

/// A dependent schema evaluates where its key is present: a class without card and one with billing, and the keys left depend on it, so unevaluatedProperties is ignored, with a warning.
sealed class Dependent { // anyOf
  DependentObject1,
  DependentObject2,
}

class DependentObject1 implements Dependent {
  Map<String, Object?> additionalProperties;
  absent 'card';
}

class DependentObject2 implements Dependent {
  String? card;
  String? billing;
}

/// A member evaluates what its own members evaluate where they match.
sealed class Nested { // oneOf
  NestedObject1,
  NestedObject2,
}

class NestedObject1 implements Nested {
  required String a;
  closed;
}

class NestedObject2 implements Nested {
  required String b;
  closed;
}

/// additionalProperties in a member evaluates every key, and so does a member's own unevaluatedProperties.
typedef Everything = Map<String, String>;

/// A key a member's pattern matches is evaluated; one nothing names but required is not.
typedef Patterned = Never;

/// Keys dependentRequired and propertyNames name are left out where nothing evaluates them.
typedef Named = Map<String, Never>;

/// Without then, if alone evaluates where it admits the value: a class with w; Dart has no type for a w that is not a string, so else is read for every value, with a warning: a class with y.
sealed class ElseOnly { // anyOf
  ElseOnlyObject1,
  ElseOnlyObject2,
}

class ElseOnlyObject1 implements ElseOnly {
  ElseOnlyObject1Kind? kind;
  String? w;
  closed;
}

enum ElseOnlyObject1Kind {
  a('a'),
}

class ElseOnlyObject2 implements ElseOnly {
  ElseOnlyObject2Kind? kind;
  String? y;
  closed;
}

enum ElseOnlyObject2Kind {
  a('a'),
  b('b'),
}

/// Without else, nothing more is evaluated where if does not admit the value.
typedef ThenOnly = Map<String, Never>;

/// A member's members evaluate where both match.
sealed class Deep { // oneOf
  DeepObject1,
  DeepObject2,
}

sealed class DeepObject1 implements Deep { // oneOf
  DeepObject1Object1,
  DeepObject1Object2,
}

class DeepObject1Object1 implements DeepObject1 {
  required String a;
  closed;
}

class DeepObject1Object2 implements DeepObject1 {
  required String b;
  closed;
}

class DeepObject2 implements Deep {
  required String c;
  closed;
}

/// A member's patterns evaluate the keys they match where it matches: the keys left depend on which anyOf members match, so unevaluatedProperties is ignored, with a warning.
sealed class BranchPattern { // anyOf
  BranchPatternObject1,
  BranchPatternObject2,
}

class BranchPatternObject1 implements BranchPattern {
  required String xA; // 'x-a'
  Map<String, Object?> additionalProperties;
}

class BranchPatternObject2 implements BranchPattern {
  String? a;
  required Object? xA; // 'x-a'
}

/// A member's own keyword sees only what the member evaluates, in the view it is in, not the id its parent declares; a oneOf member matches alone only where the other's property is not a string, which it does not evaluate: no value is admitted.
typedef Account = Never;

/// Without an applicator they are additionalProperties and items, each of which values of other kinds pass: oneOf leaves the lists and objects that one of them rejects.
sealed class Alone { // oneOf
  AloneList(List<Object?>),
  AloneMap(Map<String, Object?>),
}

/// not evaluates nothing, so beside it they are additionalProperties too.
class BesideNot {
  Map<String, String> additionalProperties;
  absent 'b';
}

/// Nor does then without if, which is not read.
typedef ThenWithoutIf = Map<String, String>;

/// if alone evaluates where it admits the value: unevaluatedProperties is ignored, with a warning.
typedef IfAlone = Object?;

/// Items past those prefixItems evaluate are not admitted; those left differ by position, so `List<Object?>`, with a note.
typedef Prefix = List<Object?>;

/// Each member evaluates its own prefix where it matches, and the keyword types the others: they differ by position, so `List<Object?>`, with a note.
typedef Alternatives = List<Object?>;

/// A member that evaluates every item, and a member's member that evaluates a prefix.
sealed class DeepItems { // anyOf
  DeepItemsStringList(List<String>),
  DeepItemsNumList(List<num>),
}

/// items in a member evaluates every item.
typedef AllItems = List<String>;

/// contains evaluates the items that match it, and no other item is admitted: every item is a string.
typedef Contains = List<String>;

/// Where if is on any string, else is read for every value, with a warning: each class is closed to the keys it evaluates.
sealed class Undecided { // anyOf
  UndecidedObject1,
  UndecidedObject2,
}

class UndecidedObject1 implements Undecided {
  UndecidedObject1Kind? kind;
  String? x;
  closed;
}

enum UndecidedObject1Kind {
  a('a'),
}

class UndecidedObject2 implements Undecided {
  String? kind;
  String? y;
  closed;
}

/// unevaluatedItems is items where nothing evaluates the rest, located where it is.
typedef RestItems = List<String>;

// POST /accounts
mutation postAccounts: PostAccountsOperation -> PostAccountsResult {
  Account? body; // application/json
  /// ok
  204 PostAccountsResult204;
  unexpected PostAccountsResultUnexpected;
  other PostAccountsResultOther;
  future PostAccountsResultFuture;
  dataOrThrow: void;
}
