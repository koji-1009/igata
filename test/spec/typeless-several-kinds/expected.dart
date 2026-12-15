/// Object keywords constrain only the objects and array keywords only the arrays; the values of other kinds pass both.
///
/// Min items: `1`
sealed class RequiredOrItems { // oneOf, or null
  RequiredOrItemsObject1,
  RequiredOrItemsList(List<Object?>),
  RequiredOrItemsString(String),
  RequiredOrItemsNum(num),
  RequiredOrItemsBool(bool),
}

class RequiredOrItemsObject1 implements RequiredOrItems {
  required Object? a;
}

/// So do dependentRequired and minItems.
///
/// Min items: `1`
sealed class DependentOrItems { // oneOf, or null
  DependentOrItemsObject1,
  DependentOrItemsList(List<Object?>),
  DependentOrItemsString(String),
  DependentOrItemsNum(num),
  DependentOrItemsBool(bool),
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
sealed class KeysOrContains { // oneOf, or null
  KeysOrContainsObject1,
  KeysOrContainsList(List<Object?>),
  KeysOrContainsString(String),
  KeysOrContainsNum(num),
  KeysOrContainsBool(bool),
}

class KeysOrContainsObject1 implements KeysOrContains {
  IgataOmittable<Object?> a;
  closed;
}

/// So do dependentSchemas and items.
sealed class SchemasOrItems { // oneOf, or null
  SchemasOrItemsObject1,
  SchemasOrItemsStringList(List<String>),
  SchemasOrItemsString(String),
  SchemasOrItemsNum(num),
  SchemasOrItemsBool(bool),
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
sealed class ItemsOrRequired { // oneOf, or null
  ItemsOrRequiredObject1,
  ItemsOrRequiredStringList(List<String>),
  ItemsOrRequiredString(String),
  ItemsOrRequiredNum(num),
  ItemsOrRequiredBool(bool),
}

class ItemsOrRequiredObject1 implements ItemsOrRequired {
  required Object? a;
}

/// So do contains and dependentRequired.
sealed class ContainsOrDependent { // oneOf, or null
  ContainsOrDependentObject1,
  ContainsOrDependentList(List<Object?>),
  ContainsOrDependentString(String),
  ContainsOrDependentNum(num),
  ContainsOrDependentBool(bool),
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
sealed class ContainsOrClosed { // oneOf, or null
  ContainsOrClosedVariant1(Map<String, Never>),
  ContainsOrClosedList(List<Object?>),
  ContainsOrClosedString(String),
  ContainsOrClosedNum(num),
  ContainsOrClosedBool(bool),
}

/// String keywords beside them constrain only the strings: no Dart type says more than any value.
///
/// Pattern: `^a`
typedef ContainsOrPrefixed = Object?;

/// So do string lengths beside object keywords.
///
/// Max length: `0`
sealed class RequiredOrEmpty { // oneOf, or null
  RequiredOrEmptyObject1,
  RequiredOrEmptyList(List<Object?>),
  RequiredOrEmptyString(String),
  RequiredOrEmptyNum(num),
  RequiredOrEmptyBool(bool),
}

class RequiredOrEmptyObject1 implements RequiredOrEmpty {
  required Object? a;
}

/// So do bounds, which constrain only the numbers.
///
/// Minimum: `1`
/// Maximum: `2`
/// Min items: `1`
typedef ItemsOrNumber = Object?;

/// allOf members without type ask the same value, so their keywords count with the schema's own.
///
/// Min items: `1`
sealed class RequiredOrMemberItems { // oneOf, or null
  RequiredOrMemberItemsObject1,
  RequiredOrMemberItemsList(List<Object?>),
  RequiredOrMemberItemsString(String),
  RequiredOrMemberItemsNum(num),
  RequiredOrMemberItemsBool(bool),
}

class RequiredOrMemberItemsObject1 implements RequiredOrMemberItems {
  required Object? a;
}

/// So do those of members of members.
///
/// Min items: `1`
sealed class ItemsOrMemberDependent { // oneOf, or null
  ItemsOrMemberDependentObject1,
  ItemsOrMemberDependentList(List<Object?>),
  ItemsOrMemberDependentString(String),
  ItemsOrMemberDependentNum(num),
  ItemsOrMemberDependentBool(bool),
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
sealed class AnyOfKind { // anyOf, or null
  AnyOfKindList(List<Object?>),
  AnyOfKindString(String),
  AnyOfKindNum(num),
  AnyOfKindBool(bool),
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
  IgataOmittable<Object?> a;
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

/// Without type in the parent too, the member's keywords constrain only their kinds: any value.
///
/// Pattern: `^a`
typedef MemberOfAnyType = Object?;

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
  AnyMemberObject2,
}

class AnyMemberObject1 implements AnyMember {
  required Object? a;
}

class AnyMemberObject2 implements AnyMember {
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
sealed class NoObjectsString { // oneOf, or null
  NoObjectsStringList(List<Object?>),
  NoObjectsStringString(String),
  NoObjectsStringNum(num),
  NoObjectsStringBool(bool),
}

sealed class NoObjectsOnly { // oneOf, or null
  NoObjectsOnlyList(List<Object?>),
  NoObjectsOnlyString(String),
  NoObjectsOnlyNum(num),
  NoObjectsOnlyBool(bool),
}

/// Min length: `1`
sealed class NoObjectsOrItems { // oneOf, or null
  NoObjectsOrItemsStringList(List<String>),
  NoObjectsOrItemsString(String),
  NoObjectsOrItemsNum(num),
  NoObjectsOrItemsBool(bool),
}

sealed class ItemsNoObjects { // oneOf, or null
  ItemsNoObjectsStringList(List<String>),
  ItemsNoObjectsString(String),
  ItemsNoObjectsNum(num),
  ItemsNoObjectsBool(bool),
}
