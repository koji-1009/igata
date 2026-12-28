/// A type in an allOf member says the kind: minItems constrains only arrays, so every object passes.
typedef ItemsOfObject = Map<String, Object?>;

typedef Anything = Map<String, Object?>;

/// So does the type of an allOf member's $ref target.
typedef ItemsOfReference = Anything;

/// So do the types of all oneOf members together: the kinds of one of them.
sealed class ItemsOfOneOf { // oneOf
  ItemsOfOneOfMap(Map<String, Object?>),
  ItemsOfOneOfString(String),
}

/// And of all anyOf members, through $ref too; an array is one of those kinds, so minItems constrains it.
///
/// Min items: `1`
sealed class ItemsOfAnyOfRefs { // anyOf
  ItemsOfAnyOfRefsAnything(Anything),
  ItemsOfAnyOfRefsList(List<Object?>),
}

/// A member without type admits every value of the kinds its keywords do not ask of: arrays of one to three items, or a value of another kind.
///
/// Min items: `1`
sealed class ItemsOfSomeTyped { // anyOf, or null
  ItemsOfSomeTypedMap(Map<String, Object?>),
  ItemsOfSomeTypedList(List<Object?>),
  ItemsOfSomeTypedString(String),
  ItemsOfSomeTypedNum(num),
  ItemsOfSomeTypedBool(bool),
}

/// const and enum say the kinds of the values they list, as type does: minItems constrains the arrays, and the string passes it.
enum ItemsOfEnum {
  value1(<Object?>['a']),
  none('none'),
}

/// Values of every kind say theirs: only the empty array fails minItems.
enum ItemsOfEnumKinds { // or null
  value1(<Object?>[1]),
  value2(<String, Object?>{'a': 1}),
  $2(2),
  true$(true),
}

/// So do those of an allOf member.
enum ItemsOfEnumMember {
  value1(<Object?>['a']),
  none('none'),
}

/// And of every anyOf member together, const among them.
///
/// Min items: `1`
sealed class ItemsOfConstOrArray { // anyOf
  ItemsOfConstOrArrayString,
  ItemsOfConstOrArrayList(List<Object?>),
}

enum ItemsOfConstOrArrayString implements ItemsOfConstOrArray {
  x('x'),
}

/// So do the kinds of nested members, and the other kinds they name pass dependentRequired.
sealed class ItemsOfObjectOrNull { // anyOf, or null
  ItemsOfObjectOrNullObject1,
  ItemsOfObjectOrNullObject2,
}

class ItemsOfObjectOrNullObject1 implements ItemsOfObjectOrNull {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class ItemsOfObjectOrNullObject2 implements ItemsOfObjectOrNull {
  required Object? b;
}

/// A typed member that requires a key a closed object forbids keeps its arrays too.
///
/// Min items: `1`
typedef ClosedTypedMember = List<Object?>;

/// Without type, required asks only of objects and the anyOf members only of arrays: objects with x, or a value of another kind.
sealed class RequiredOrAnyItems { // anyOf, or null
  RequiredOrAnyItemsObject1,
  RequiredOrAnyItemsList(List<Object?>),
  RequiredOrAnyItemsString(String),
  RequiredOrAnyItemsNum(num),
  RequiredOrAnyItemsBool(bool),
}

class RequiredOrAnyItemsObject1 implements RequiredOrAnyItems {
  required Object? x;
}

/// String keywords in an allOf member ask only of strings: objects with a, the empty string, or a value of another kind.
///
/// Max length: `0`
sealed class RequiredOrMemberEmpty { // oneOf, or null
  RequiredOrMemberEmptyObject1,
  RequiredOrMemberEmptyList(List<Object?>),
  RequiredOrMemberEmptyString(String),
  RequiredOrMemberEmptyNum(num),
  RequiredOrMemberEmptyBool(bool),
}

class RequiredOrMemberEmptyObject1 implements RequiredOrMemberEmpty {
  required Object? a;
}

/// An if / then of both kinds is read kind by kind: the objects are a class with a and b and one without a, the arrays one list.
sealed class IfOfBothKinds { // oneOf, or null
  IfOfBothKindsObject1,
  IfOfBothKindsList(List<Object?>),
}

sealed class IfOfBothKindsObject1 implements IfOfBothKinds { // oneOf
  IfOfBothKindsObject1Object1,
  IfOfBothKindsObject1Object2,
}

class IfOfBothKindsObject1Object1 implements IfOfBothKindsObject1 {
  required Object? a;
  required Object? b;
}

class IfOfBothKindsObject1Object2 implements IfOfBothKindsObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// maxItems in if makes the items depend on the length: the if / then is ignored, with a warning, and the items are any value.
typedef IfShort = List<Object?>;

/// minItems: 0 in if admits every array.
typedef IfAnyLength = List<String>;

/// A member's then of another kind applies to the values its if admits.
sealed class BranchOfOtherKind { // oneOf
  BranchOfOtherKindObject1,
  BranchOfOtherKindList(List<Object?>),
}

class BranchOfOtherKindObject1 implements BranchOfOtherKind {
  IgataOmittable<Object?> b;
  required Object? a;
}

/// A type name JSON Schema does not have admits every value, so every other kind passes dependentRequired.
sealed class UnknownTypeName { // oneOf, or null
  UnknownTypeNameObject1,
  UnknownTypeNameList(List<Object?>),
  UnknownTypeNameString(String),
  UnknownTypeNameNum(num),
  UnknownTypeNameBool(bool),
}

sealed class UnknownTypeNameObject1 implements UnknownTypeName { // anyOf
  UnknownTypeNameObject1Object1,
  UnknownTypeNameObject1Object2,
}

class UnknownTypeNameObject1Object1 implements UnknownTypeNameObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class UnknownTypeNameObject1Object2 implements UnknownTypeNameObject1 {
  required Object? b;
}

/// And passes a member without type.
sealed class UnknownTypeMember { // oneOf, or null
  UnknownTypeMemberObject1,
  UnknownTypeMemberList(List<Object?>),
  UnknownTypeMemberString(String),
  UnknownTypeMemberNum(num),
  UnknownTypeMemberBool(bool),
}

class UnknownTypeMemberObject1 implements UnknownTypeMember {
  required Object? a;
}

/// constructor is no kind either.
sealed class PrototypeTypeName { // oneOf, or null
  PrototypeTypeNameObject1,
  PrototypeTypeNameList(List<Object?>),
  PrototypeTypeNameString(String),
  PrototypeTypeNameNum(num),
  PrototypeTypeNameBool(bool),
}

sealed class PrototypeTypeNameObject1 implements PrototypeTypeName { // anyOf
  PrototypeTypeNameObject1Object1,
  PrototypeTypeNameObject1Object2,
}

class PrototypeTypeNameObject1Object1 implements PrototypeTypeNameObject1 {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class PrototypeTypeNameObject1Object2 implements PrototypeTypeNameObject1 {
  required Object? b;
}

/// A typed if in a member is only a condition: strings fail it and pass.
sealed class TypedIf { // oneOf
  TypedIfObject1,
  TypedIfString(String),
}

class TypedIfObject1 implements TypedIf {
  required Object? a;
  required Object? b;
}

/// Keywords alone say no kind: minItems asks only of arrays, and any value is left.
///
/// Min items: `1`
typedef Sized = Object?;

/// Next to a type, a $ref target without one leaves the kinds the type says: the objects are a class, the arrays a list.
sealed class RefTargetKeywords { // oneOf
  RefTargetKeywordsObject1,
  RefTargetKeywordsList(List<Object?>),
}

class RefTargetKeywordsObject1 implements RefTargetKeywords {
  bool? flag;
}

sealed class Flagged { // oneOf, or null
  FlaggedObject1,
  FlaggedList(List<Object?>),
  FlaggedString(String),
  FlaggedNum(num),
  FlaggedBool(bool),
}

class FlaggedObject1 implements Flagged {
  bool? flag;
}

/// So with the strings beside a target whose properties ask only of objects.
sealed class RefTargetStrings { // oneOf
  RefTargetStringsObject1,
  RefTargetStringsString(String),
}

class RefTargetStringsObject1 implements RefTargetStrings {
  bool? flag;
}

/// And the arrays beside an allOf member's target.
sealed class MemberTargetKeywords { // oneOf, or null
  MemberTargetKeywordsObject1,
  MemberTargetKeywordsList(List<Object?>),
}

class MemberTargetKeywordsObject1 implements MemberTargetKeywords {
  bool? flag;
}
