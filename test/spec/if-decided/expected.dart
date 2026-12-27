typedef Amount = num;

sealed class Flag { // anyOf
  FlagString(String),
  FlagBool(bool),
}

typedef Nothing = Never;

typedef NothingByKind = Never;

class Square {
  String get shape => 'square';
  required num side;
  num? radius;
}

class Both {
  required String x;
  required String y;
}

class Odd {
  String? a;
}

sealed class Patterned { // oneOf
  PatternedObject1,
  PatternedObject2,
}

class PatternedObject1 implements Patterned {
  required String kind;
  Map<String, Object?> additionalProperties;
}

class PatternedObject2 implements Patterned {
  required int kind;
  Map<String, Object?> additionalProperties;
}

sealed class TwoConditions { // oneOf
  TwoConditionsObject1,
  TwoConditionsObject2,
}

sealed class TwoConditionsObject1 implements TwoConditions { // oneOf
  TwoConditionsObject1Object1,
  TwoConditionsObject1Object2,
}

class TwoConditionsObject1Object1 implements TwoConditionsObject1 {
  String get kind => 'a';
  String get size => 's';
  String? x;
  String? p;
}

class TwoConditionsObject1Object2 implements TwoConditionsObject1 {
  String get kind => 'b';
  String get size => 's';
  String? y;
  String? p;
}

sealed class TwoConditionsObject2 implements TwoConditions { // oneOf
  TwoConditionsObject2Object1,
  TwoConditionsObject2Object2,
}

class TwoConditionsObject2Object1 implements TwoConditionsObject2 {
  String get kind => 'a';
  String get size => 'l';
  String? x;
  String? q;
}

class TwoConditionsObject2Object2 implements TwoConditionsObject2 {
  String get kind => 'b';
  String get size => 'l';
  String? y;
  String? q;
}

class UnionBound {
  StringOrInt? v;
  String? w;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

sealed class UnionNarrowed { // oneOf
  UnionNarrowedObject1,
  UnionNarrowedObject2,
}

class UnionNarrowedObject1 implements UnionNarrowed {
  /// Max length: `1`
  UnionNarrowedObject1V? v;
  required String w;
}

/// Max length: `1`
sealed class UnionNarrowedObject1V { // oneOf
  UnionNarrowedObject1VInt(int),
  UnionNarrowedObject1VString,
}

enum UnionNarrowedObject1VString implements UnionNarrowedObject1V {
  a('a'),
}

class UnionNarrowedObject2 implements UnionNarrowed {
  UnionNarrowedObject2V? v;
  absent 'w';
}

sealed class UnionNarrowedObject2V { // oneOf
  UnionNarrowedObject2VInt(int),
  UnionNarrowedObject2VString,
}

enum UnionNarrowedObject2VString implements UnionNarrowedObject2V {
  a('a'),
  bb('bb'),
}

sealed class UnionCollapsed { // oneOf
  UnionCollapsedObject1,
  UnionCollapsedObject2,
}

class UnionCollapsedObject1 implements UnionCollapsed {
  int? v;
  required String w;
}

class UnionCollapsedObject2 implements UnionCollapsed {
  StringOrInt? v;
  absent 'w';
}

class Undeclared {
  UndeclaredKind? kind;
  IgataOmittable<Object?> n;
}

enum UndeclaredKind {
  a('a'),
  b('b'),
}

sealed class UnreadablePattern { // oneOf
  UnreadablePatternObject1,
  UnreadablePatternObject2,
}

class UnreadablePatternObject1 implements UnreadablePattern {
  /// Minimum: `0`
  IgataOmittable<Object?> n;
  required Object? k;
  Map<String, Object?> additionalProperties;
}

class UnreadablePatternObject2 implements UnreadablePattern {
  Map<String, Object?> additionalProperties;
  absent 'k';
}

typedef NoFacet = Map<String, Object?>;

class NotKind {
  int? n;
}

class SizedEnum {
  SizedEnumSize? size;
  String? unit;
}

enum SizedEnumSize {
  s('s'),
  m('m'),
  l('l'),
}

class IfAllOfTypes {
  StringOrInt? a;
  String? b;
}

enum IfNestedIf {
  a('a'),
  b('b'),
}

class IfNotEmpty {
  String? a;
}
