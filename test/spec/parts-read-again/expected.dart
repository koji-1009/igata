/// A closed schema reads its if itself: what that evaluates is not left.
class Item {
  String? kind;
  required String code;
  closed;
}

typedef Alias = Item;

/// What the second if evaluates is known once it is read.
class Two {
  String? kind;
  required String code;
  absent 'note';
  closed;
}

sealed class Base { // oneOf
  BaseObject1,
  BaseObject2,
}

class BaseObject1 implements Base {
  String get kind => 'a';
  String? x;
}

class BaseObject2 implements Base {
  String get kind => 'b';
}

typedef First = Base;

/// The not of the target is applied, whatever read it before.
sealed class Second { // oneOf
  SecondObject1,
  SecondObject2,
}

class SecondObject1 implements Second {
  String get size => 'l';
  String get kind => 'a';
  String? x;
}

class SecondObject2 implements Second {
  String get size => 'l';
  String get kind => 'b';
}

/// Both ifs are read without a type.
sealed class Typeless { // oneOf, or null
  TypelessObject1,
  TypelessList(List<Object?>),
  TypelessString(String),
  TypelessNum(num),
  TypelessBool(bool),
}

sealed class TypelessObject1 implements Typeless { // oneOf
  TypelessObject1Object1,
  TypelessObject1Object2,
}

class TypelessObject1Object1 implements TypelessObject1 {
  String get kind => 'm';
  TypelessObject1Object1V? v;
  required String c;
}

sealed class TypelessObject1Object1V { // oneOf
  TypelessObject1Object1VString,
  TypelessObject1Object1VInt(int),
}

enum TypelessObject1Object1VString implements TypelessObject1Object1V {
  low('low'),
  high('high'),
}

class TypelessObject1Object2 implements TypelessObject1 {
  String get kind => 'n';
  TypelessObject1Object2V? v;
}

sealed class TypelessObject1Object2V { // oneOf
  TypelessObject1Object2VString,
  TypelessObject1Object2VInt(int),
}

enum TypelessObject1Object2VString implements TypelessObject1Object2V {
  low('low'),
  high('high'),
}

/// A not in if that no Dart type says is ignored alone: an empty name is on both sides.
sealed class Named { // anyOf
  NamedObject1,
  NamedObject2,
}

class NamedObject1 implements Named {
  String? name;
  required String c;
}

class NamedObject2 implements Named {
  String get name => '';
  required Object? d;
}

/// No warning of an else that no value reaches.
class Member {
  String get kind => 'a';
  String? x;
}

/// Nor in a closed schema, which reads the if of its member.
class MemberClosed {
  String get kind => 'a';
  String? x;
  closed;
}

/// Each side is closed to what it evaluates, though the member reads its if alone.
sealed class MemberSplit { // oneOf
  MemberSplitObject1,
  MemberSplitObject2,
}

class MemberSplitObject1 implements MemberSplit {
  String get kind => 'a';
  String? title;
  String? x;
  closed;
}

class MemberSplitObject2 implements MemberSplit {
  String get kind => 'b';
  String? title;
  String? y;
  closed;
}

sealed class Coded { // oneOf
  CodedObject1,
  CodedObject2,
}

class CodedObject1 implements Coded {
  String get kind => 'a';
  String? x;
}

class CodedObject2 implements Coded {
  String get kind => 'b';
  String? y;
}

/// So where the if is that of the target.
sealed class RefSplit { // oneOf
  RefSplitObject1,
  RefSplitObject2,
}

class RefSplitObject1 implements RefSplit {
  String get kind => 'a';
  String? x;
  closed;
}

class RefSplitObject2 implements RefSplit {
  String get kind => 'b';
  String? y;
  closed;
}

/// The sides of the if in else are of one member of the oneOf: no value is of both for that.
class OneMember {
  required String c;
  String? a;
}

class Titled {
  String? title;
}

/// The target of a $dynamicRef is read with what is beside it.
sealed class Dynamic { // oneOf
  DynamicObject1,
  DynamicObject2,
}

class DynamicObject1 implements Dynamic {
  String get size => 'l';
  String get type => 'box';
}

class DynamicObject2 implements Dynamic {
  required DynamicObject2Size size;
  String get type => 'letter';
}

enum DynamicObject2Size {
  s('s'),
  l('l'),
}

class Part {
  PartType? type;
}

enum PartType {
  box('box'),
  letter('letter'),
}
