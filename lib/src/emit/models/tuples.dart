/// A tuple's class: its items are its fields, and its JSON is the array.
library;

import '../../ir/nominal_ir.dart';
import '../../options.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'shared.dart';

/// Writes [t], a tuple's class: its items are its fields, `item1`, `item2`,
/// …, and its constructor's positional arguments; its JSON is the array.
void writeTuple(CodeWriter w, Codec codec, TupleDecl t, Serializer serializer) {
  final count = t.items.length;
  final names = [for (var i = 1; i <= count; i++) 'item$i'];
  void fromJson() {
    w
      ..line()
      ..line(
        '/// Decodes a [${t.name}] from [json], the JSON at [path]; throws',
      )
      ..line(
        '/// [FormatException], saying where, for a value its schema does not',
      )
      ..line('/// admit.')
      ..line(
        "factory ${t.name}.fromJson(Object? json, [String path = r'\$']) =>",
      )
      ..line('    _decode(json, path);')
      ..line()
      ..line('static ${t.name} _decode(Object? json, String path) =>')
      ..line('    ${codec.decodeTuple(t.name, t.items, 'json', r'$path')};');
  }

  void toJson() {
    final items = [
      for (var i = 0; i < count; i++) codec.encode(t.items[i], names[i]),
    ];
    w
      ..line()
      ..line('/// This value as JSON.');
    if (t.unions.isNotEmpty) w.line('@override');
    w.line('List<Object?> toJson() => [${items.join(', ')}];');
  }

  final implements = implementsClause(t.unions);
  w
    ..doc(t.doc)
    ..deprecated(t.doc);
  switch (serializer) {
    case Serializer.plain || Serializer.equatable:
      w.block('final class ${t.name}${withMixin(serializer)}$implements {', () {
        w
          ..line('/// Creates a [${t.name}] of its items.')
          ..line(
            'const ${t.name}(${[for (final n in names) 'this.$n'].join(', ')});',
          );
        fromJson();
        for (var i = 0; i < count; i++) {
          w
            ..line()
            ..line('/// Item ${i + 1}.')
            ..line('final ${codec.typeName(t.items[i])} ${names[i]};');
        }
        toJson();
        if (serializer == Serializer.equatable) {
          writeProps(w, names);
          return;
        }
        final equal = [
          for (var i = 0; i < count; i++)
            codec.equals(t.items[i], names[i], 'other.${names[i]}'),
        ];
        final hashes = [
          for (var i = 0; i < count; i++) codec.hash(t.items[i], names[i]),
        ];
        w
          ..line()
          ..line('@override')
          ..line('bool operator ==(Object other) =>')
          ..line(
            '    identical(this, other) || other is ${t.name} && '
            '${equal.join(' && ')};',
          )
          ..line()
          ..line('@override')
          ..line('int get hashCode => Object.hashAll([${hashes.join(', ')}]);')
          ..line()
          ..line('@override')
          ..line(
            "String toString() => '${dartStringBody(t.name)}("
            "${[for (final n in names) '\$$n'].join(', ')})';",
          );
      });
    case Serializer.freezed:
      w
        ..line(freezedAnnotation)
        ..block('abstract class ${t.name} with _\$${t.name}$implements {', () {
          w
            ..line('/// Creates a [${t.name}] of its items.')
            ..block('const factory ${t.name}(', () {
              for (var i = 0; i < count; i++) {
                w
                  ..line('/// Item ${i + 1}.')
                  ..line('${codec.typeName(t.items[i])} ${names[i]},');
              }
            }, ') = _${t.name};')
            ..line()
            ..line('const ${t.name}._();');
          fromJson();
          toJson();
        });
  }
}
