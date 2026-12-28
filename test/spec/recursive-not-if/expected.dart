/// Its child is Child, though the type beside says so too.
sealed class Parent { // oneOf
  ParentObject1,
  ParentObject2,
}

class ParentObject1 implements Parent {
  String get kind => 'branch';
  required Child child;
}

/// The not asks of parent, whose schema reaches this one: it is ignored, though Parent comes first.
class Child {
  Parent? parent;
}

class ParentObject2 implements Parent {
  String get kind => 'leaf';
  Map<String, Object?>? child;
}

/// So where this comes first.
class Item {
  ItemList? list;
}

class ItemList {
  Item? first;
}

class Folder {
  Entry? entry;
}

/// Nor is an if read that asks of folder: the key then declares is a field.
class Entry {
  Folder? folder;
  IgataOmittable<Object?> name;
}

/// A schema outside the cycle refers to Entry: it is Entry.
class User {
  /// The first.
  Entry? first;
  Entry? last;
}

/// A length asks nothing a Dart type says, also of text, which reaches this schema: one class.
class Block {
  required BlockKind kind;
  RichText? text;
}

enum BlockKind {
  heading('heading'),
  body('body'),
}

sealed class RichText { // oneOf
  RichTextString(String),
  RichTextBlockList(List<Block>),
}

/// Nor one that leaves each value text lists.
class Sized {
  required SizedKind kind;
  SizedText? text;
}

enum SizedKind {
  heading('heading'),
  body('body'),
}

sealed class SizedText { // oneOf
  SizedTextString,
  SizedTextSizedList(List<Sized>),
}

enum SizedTextString implements SizedText {
  short('short'),
  long('long'),
}

/// One that leaves out a value text lists makes a class for each side.
sealed class Cut { // oneOf
  CutObject1,
  CutObject2,
}

class CutObject1 implements Cut {
  String get kind => 'heading';
  /// Max length: `4`
  CutObject1Text? text;
}

/// Max length: `4`
sealed class CutObject1Text { // oneOf
  CutObject1TextString,
  CutObject1TextCutList(List<Cut>),
}

enum CutObject1TextString implements CutObject1Text {
  long('long'),
}

sealed class CutText { // oneOf
  CutTextString,
  CutTextCutList(List<Cut>),
}

enum CutTextString implements CutText {
  short('short'),
  long('long'),
}

class CutObject2 implements Cut {
  String get kind => 'body';
  CutText? text;
}

/// The second member admits each value of the first, whose v reaches this schema: it is left.
class Tree {
  required Map<String, Object?> v;
}

class Group {
  Tree? inner;
}
