/// Object keywords constrain only the objects and array keywords only the arrays.
///
/// Min items: `1`
sealed class RequiredOrItems { // oneOf
  RequiredOrItemsObject1,
  RequiredOrItemsList(List<Object?>),
}

class RequiredOrItemsObject1 implements RequiredOrItems {
  required Object? a;
}

/// So do dependentRequired and minItems.
///
/// Min items: `1`
sealed class DependentOrItems { // oneOf
  DependentOrItemsObject1,
  DependentOrItemsList(List<Object?>),
}

sealed class DependentOrItemsObject1 implements DependentOrItems { // anyOf
  DependentOrItemsObject1Object1,
  DependentOrItemsObject1Object2,
}

class DependentOrItemsObject1Object1 implements DependentOrItemsObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class DependentOrItemsObject1Object2 implements DependentOrItemsObject1 {
  required Object? b;
}

/// So do propertyNames and contains.
sealed class KeysOrContains { // oneOf
  KeysOrContainsObject1,
  KeysOrContainsList(List<Object?>),
}

class KeysOrContainsObject1 implements KeysOrContains {
  Omittable<Object?> a;
  closed;
}

/// So do dependentSchemas and items.
sealed class SchemasOrItems { // oneOf
  SchemasOrItemsObject1,
  SchemasOrItemsStringList(List<String>),
}

sealed class SchemasOrItemsObject1 implements SchemasOrItems { // anyOf
  SchemasOrItemsObject1Object1,
  SchemasOrItemsObject1Object2,
}

class SchemasOrItemsObject1Object1 implements SchemasOrItemsObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class SchemasOrItemsObject1Object2 implements SchemasOrItemsObject1 {
  required Object? b;
}

/// So do items and required.
sealed class ItemsOrRequired { // oneOf
  ItemsOrRequiredObject1,
  ItemsOrRequiredStringList(List<String>),
}

class ItemsOrRequiredObject1 implements ItemsOrRequired {
  required Object? a;
}

/// So do contains and dependentRequired.
sealed class ContainsOrDependent { // oneOf
  ContainsOrDependentObject1,
  ContainsOrDependentList(List<Object?>),
}

sealed class ContainsOrDependentObject1 implements ContainsOrDependent { // anyOf
  ContainsOrDependentObject1Object1,
  ContainsOrDependentObject1Object2,
}

class ContainsOrDependentObject1Object1 implements ContainsOrDependentObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class ContainsOrDependentObject1Object2 implements ContainsOrDependentObject1 {
  required Object? b;
}

/// So do contains and unevaluatedProperties, which contains does not evaluate for.
sealed class ContainsOrClosed { // oneOf
  ContainsOrClosedVariant1(Map<String, Never>),
  ContainsOrClosedList(List<Object?>),
}

/// String keywords beside them constrain the strings, a kind the value can be, which they leave String.
///
/// Pattern: `^a`
sealed class ContainsOrPrefixed { // oneOf
  ContainsOrPrefixedList(List<Object?>),
  ContainsOrPrefixedString(String),
}

/// So do string lengths beside object keywords.
///
/// Max length: `0`
sealed class RequiredOrEmpty { // oneOf
  RequiredOrEmptyObject1,
  RequiredOrEmptyString(String),
}

class RequiredOrEmptyObject1 implements RequiredOrEmpty {
  required Object? a;
}

/// Bounds constrain the numbers, which they leave num.
///
/// Minimum: `1`
/// Maximum: `2`
/// Min items: `1`
sealed class ItemsOrNumber { // oneOf
  ItemsOrNumberList(List<Object?>),
  ItemsOrNumberNum(num),
}

/// allOf members without type ask the same value, so their keywords count with the schema's own.
///
/// Min items: `1`
sealed class RequiredOrMemberItems { // oneOf
  RequiredOrMemberItemsObject1,
  RequiredOrMemberItemsList(List<Object?>),
}

class RequiredOrMemberItemsObject1 implements RequiredOrMemberItems {
  required Object? a;
}

/// So do those of members of members.
///
/// Min items: `1`
sealed class ItemsOrMemberDependent { // oneOf
  ItemsOrMemberDependentObject1,
  ItemsOrMemberDependentList(List<Object?>),
}

sealed class ItemsOrMemberDependentObject1 implements ItemsOrMemberDependent { // anyOf
  ItemsOrMemberDependentObject1Object1,
  ItemsOrMemberDependentObject1Object2,
}

class ItemsOrMemberDependentObject1Object1 implements ItemsOrMemberDependentObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class ItemsOrMemberDependentObject1Object2 implements ItemsOrMemberDependentObject1 {
  required Object? b;
}

/// So do anyOf members: each constrains its own kind, and the schema's other kinds pass it.
sealed class AnyOfKind { // anyOf
  AnyOfKindList(List<Object?>),
  AnyOfKindMap(Map<String, Object?>),
}

/// A member with keywords of several kinds constrains each kind by its own.
///
/// Min items: `1`
sealed class MemberDependentOrItems { // oneOf
  MemberDependentOrItemsObject1,
  MemberDependentOrItemsList(List<Object?>),
}

sealed class MemberDependentOrItemsObject1 implements MemberDependentOrItems { // anyOf
  MemberDependentOrItemsObject1Object1,
  MemberDependentOrItemsObject1Object2,
}

class MemberDependentOrItemsObject1Object1 implements MemberDependentOrItemsObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class MemberDependentOrItemsObject1Object2 implements MemberDependentOrItemsObject1 {
  required Object? b;
}

/// So does one with propertyNames and contains.
sealed class MemberKeysOrContains { // oneOf
  MemberKeysOrContainsObject1,
  MemberKeysOrContainsList(List<Object?>),
}

class MemberKeysOrContainsObject1 implements MemberKeysOrContains {
  Omittable<Object?> a;
  closed;
}

/// Other kinds the parent's type names pass it.
///
/// Min items: `1`
sealed class MemberOrNull { // oneOf, or null
  MemberOrNullObject1,
  MemberOrNullList(List<Object?>),
}

class MemberOrNullObject1 implements MemberOrNull {
  required Object? a;
}

/// So does one whose own member has keywords of another kind.
class NestedMemberOrNull { // or null
  required Object? a;
}

/// So does one whose anyOf members are of several kinds: every object passes one, every array the other.
sealed class EitherMemberOrNull { // anyOf, or null
  EitherMemberOrNullList(List<Object?>),
  EitherMemberOrNullMap(Map<String, Object?>),
}

/// Without type in the parent, the member is the kinds its keywords say.
///
/// Pattern: `^a`
sealed class MemberOfAnyType { // oneOf
  MemberOfAnyTypeList(List<Object?>),
  MemberOfAnyTypeString(String),
}

/// A closed object admits no object that requires a key it forbids; the member's arrays stay.
///
/// Min items: `1`
typedef ClosedMember = List<Object?>?;

/// So do its strings.
///
/// Pattern: `^a`
typedef ClosedMemberOrString = String;

/// anyOf members constrain each kind by their own keywords too.
sealed class AnyMember { // anyOf
  AnyMemberObject1,
  AnyMemberList(List<Object?>),
  AnyMemberObject3,
}

class AnyMemberObject1 implements AnyMember {
  required Object? a;
}

class AnyMemberObject3 implements AnyMember {
  required Object? b;
}

/// An if / then whose objects differ by a key is read kind by kind: a class with a and b and one without a; the arrays it admits are a list.
sealed class ThenSeveralKinds { // oneOf
  ThenSeveralKindsObject1,
  ThenSeveralKindsList(List<Object?>),
}

sealed class ThenSeveralKindsObject1 implements ThenSeveralKinds { // oneOf
  ThenSeveralKindsObject1Object1,
  ThenSeveralKindsObject1Object2,
}

class ThenSeveralKindsObject1Object1 implements ThenSeveralKindsObject1 {
  required Object? a;
  required Object? b;
}

class ThenSeveralKindsObject1Object2 implements ThenSeveralKindsObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// Min length: `1`
typedef NoObjectsString = String;

typedef NoObjectsOnly = Never;

/// Min length: `1`
sealed class NoObjectsOrItems { // oneOf
  NoObjectsOrItemsStringList(List<String>),
  NoObjectsOrItemsString(String),
}

typedef ItemsNoObjects = List<String>;
