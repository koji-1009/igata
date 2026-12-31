// What Stage 2 reads of enums, unions and parts, apart from documents: the
// names and the Dart type of an enum's values, how a union's variants
// decode, and the name a part is given.
import 'package:igata/src/ir/lowering/names.dart';
import 'package:igata/src/ir/lowering/variants.dart';
import 'package:igata/src/ir/nominal_ir.dart';
import 'package:igata/src/ir/operations/encodings.dart';
import 'package:igata/src/ir/semantics_ir.dart';
import 'package:test/test.dart';

/// The union `Json`, with [discriminator].
UnionDecl unionOf([String? discriminator]) =>
    UnionDecl(TypeName.of('Json'), Doc.none, '#/Json', exactlyOne: true)
      ..discriminator = discriminator;

/// A variant [name] of [type].
VariantDecl variant(
  String name,
  DartType type, {
  DecodeShape shape = DecodeShape.any,
  List<String> values = const [],
  bool byDefault = false,
}) => VariantDecl(
  wrapper: TypeName.of(name),
  type: type,
  shape: shape,
  at: '#/$name',
  discriminatorValues: values,
  discriminatorDefault: byDefault,
);

void main() {
  test('the Dart type of an enum is the narrowest that holds its values', () {
    for (final (values, type) in [
      (['a', 'b'], 'String'),
      ([1, -1], 'int'),
      ([1.5, 2.5], 'num'),
      ([1, 1.5], 'num'),
      ([true, false], 'bool'),
      (['a', 1], 'Object'),
      ([1, 'a'], 'Object'),
      ([true, 'a'], 'Object'),
    ]) {
      expect(enumValues(values, null).$2, type, reason: '$values');
    }
  });

  test('enum values are named from what they say', () {
    List<String> names(List<Object?> values, [List<String?>? titles]) => [
      for (final v in enumValues(values, titles).$1) v.name,
    ];
    expect(names(['say "hi"', 1, -1, true]), [
      'sayHi',
      r'$1',
      'minus1',
      r'true$',
    ]);
    expect(names([1.5, -1.5, 1e-7, 1.5e300, -0.0]), [
      r'$1_5',
      'minus1_5',
      r'$1eMinus7',
      r'$1_5e300',
      r'$0_0',
    ]);
    // Each once, by the title of the first; one without words is none.
    expect(names([1, 1.0, 2, 3], ['One', 'Again', '-', null]), [
      'one',
      r'$2',
      r'$3',
    ]);
  });

  test('a type word named after a union has another word after its name', () {
    for (final (word, after) in [
      ('JsonList', true),
      ('Json2', true),
      ('Json', false),
      ('Jsonify', false),
      ('Json_', false),
      ('MyJsonList', false),
      ('Js', false),
    ]) {
      expect(namedAfter(word, 'Json'), after, reason: word);
    }
  });

  test('the name a Content-Disposition of form-data gives a part', () {
    for (final (disposition, name) in [
      ('form-data; name="image"', 'image'),
      ('form-data; name=image', 'image'),
      ('Form-Data ; NAME = "image"', 'image'),
      ('form-data; filename="a.png"; name="image"', 'image'),
      ('form-data; name="image"; filename="a;b.png"', 'image'),
      (r'form-data; name="say \"hi\" \\"', r'say "hi" \'),
      ('form-data; name=""', ''),
      ('form-data', null),
      ('form-data; filename="a.png"', null),
      ('attachment; name="image"', null),
      ('attachment', null),
      ('; name="image"', null),
    ]) {
      expect(formDataName(disposition), name, reason: disposition);
    }
  });

  test('a union that is a variant decodes what all its variants have', () {
    final common = commonShape(const [
      DecodeShape(
        kinds: Kind.object,
        required: {'type', 'a'},
        allowed: {'type', 'a'},
        fixed: {'type': 'x', 'v': 1, 'only': true},
        forbidden: {'p', 'q'},
      ),
      DecodeShape(
        kinds: Kind.object | Kind.array,
        required: {'type', 'b'},
        allowed: {'type', 'b'},
        fixed: {'type': 'y', 'v': 1.0},
        forbidden: {'q', 'r'},
      ),
    ]);
    expect(common.kinds, Kind.object | Kind.array);
    expect(common.required, {'type'});
    expect(common.allowed, {'type', 'a', 'b'});
    expect(common.fixed, {'v': 1});
    expect(common.forbidden, {'q'});
    expect(common.literals, isNull);

    // One open to other keys leaves the union open, wherever it is.
    const open = DecodeShape(kinds: Kind.object);
    const closed = DecodeShape(kinds: Kind.object, allowed: {'a'});
    expect(commonShape(const [open, closed]).allowed, isNull);
    expect(commonShape(const [closed, open]).allowed, isNull);
    expect(commonShape(const [closed, open, closed]).allowed, isNull);
  });

  test('a variant within another decodes before it, else in order', () {
    const any = DecodeShape(kinds: Kind.object);
    const a = DecodeShape(kinds: Kind.object, required: {'a'});
    const ab = DecodeShape(kinds: Kind.object, required: {'a', 'b'});
    const c = DecodeShape(kinds: Kind.object, required: {'c'});
    List<String> order(List<(String, DecodeShape)> variants) => [
      for (final v in bySpecificity([
        for (final (name, shape) in variants)
          variant(name, const AnyType(), shape: shape),
      ]))
        v.name,
    ];
    expect(order([('Any', any), ('A', a), ('Ab', ab)]), ['Ab', 'A', 'Any']);
    expect(order([('C', c), ('A', a), ('Ab', ab)]), ['C', 'Ab', 'A']);
    expect(order([('A', a), ('Alike', a)]), ['A', 'Alike']);
  });

  group('a union keeps what it decoded', () {
    const objects = DecodeShape(kinds: Kind.object);
    const arrays = DecodeShape(kinds: Kind.array);
    const strings = PrimType(Prim.string);

    /// Whether a union of [variants], of itself, may be tried twice.
    bool twice(
      List<VariantDecl> Function(DartType self) variants, [
      String? discriminator,
    ]) {
      final union = unionOf(discriminator);
      union.variants.addAll(variants(RefType(union)));
      return holdsItselfTwice(union);
    }

    /// An object whose `type` is [value].
    DecodeShape typed(String value) => DecodeShape(
      kinds: Kind.object,
      required: const {'type'},
      fixed: {'type': value},
    );

    test('where two of a kind hold it', () {
      expect(
        twice(
          (self) => [
            variant('A', MapType(self), shape: objects),
            variant('B', MapType(self), shape: objects),
          ],
        ),
        isTrue,
      );
      expect(
        twice(
          (self) => [
            variant('A', ListType(self), shape: arrays),
            variant('B', ListType(ListType(self)), shape: arrays),
          ],
        ),
        isTrue,
      );
    });

    test('not where one does, nor where they are of two kinds', () {
      expect(
        twice(
          (self) => [
            variant('A', MapType(self), shape: objects),
            variant('B', const MapType(strings), shape: objects),
          ],
        ),
        isFalse,
      );
      expect(
        twice(
          (self) => [
            variant('A', MapType(self), shape: objects),
            variant('B', ListType(self), shape: arrays),
          ],
        ),
        isFalse,
      );
    });

    test('not where their keys tell them apart', () {
      expect(
        twice(
          (self) => [
            variant('A', MapType(self), shape: typed('a')),
            variant('B', MapType(self), shape: typed('b')),
          ],
        ),
        isFalse,
      );
      // Those of a third do not.
      expect(
        twice(
          (self) => [
            variant('A', MapType(self), shape: typed('a')),
            variant('B', MapType(self), shape: typed('b')),
            variant('C', MapType(self), shape: objects),
          ],
        ),
        isTrue,
      );
    });

    test('where the discriminator names one for the keys of another', () {
      List<VariantDecl> named(
        DartType self,
        List<String> a,
        List<String> b, {
        bool byDefault = false,
      }) => [
        variant(
          'A',
          MapType(self),
          shape: typed('a'),
          values: a,
          byDefault: byDefault,
        ),
        variant('B', MapType(self), shape: typed('b'), values: b),
      ];
      expect(twice((self) => named(self, ['a'], ['b']), 'type'), isFalse);
      expect(twice((self) => named(self, ['a', 'b'], ['b']), 'type'), isTrue);
      expect(twice((self) => named(self, ['a'], ['b', 'a']), 'type'), isTrue);
      // The default takes the values no variant has.
      expect(
        twice((self) => named(self, ['a'], ['b'], byDefault: true), 'type'),
        isFalse,
      );
      expect(
        twice((self) => named(self, ['a'], [], byDefault: true), 'type'),
        isTrue,
      );
    });

    test('where it names one and the other says nothing of it', () {
      const required = DecodeShape(kinds: Kind.object, required: {'x'});
      const lacking = DecodeShape(kinds: Kind.object, forbidden: {'x'});
      List<VariantDecl> named(
        DartType self,
        List<String> values, {
        bool byDefault = false,
      }) => [
        variant(
          'A',
          MapType(self),
          shape: required,
          values: values,
          byDefault: byDefault,
        ),
        variant('B', MapType(self), shape: lacking),
      ];
      expect(twice((self) => named(self, []), 'type'), isFalse);
      expect(twice((self) => named(self, ['a']), 'type'), isTrue);
      expect(twice((self) => named(self, [], byDefault: true), 'type'), isTrue);
    });
  });
}
