/// A class that holds the value of a typedef that would refer to itself.
library;

import '../../ir/nominal_ir.dart';
import '../../options.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'shared.dart';

/// Writes [h], a class that holds a value.
void writeHolder(
  CodeWriter w,
  Codec codec,
  HolderDecl h,
  Serializer serializer,
) {
  final type = codec.typeName(h.value);
  void constructor() {
    w
      ..line('/// Creates a [${h.name}] that holds [value].')
      ..line('const ${h.name}(this.value);');
  }

  void fromJson() {
    w
      ..line()
      ..line(
        '/// Decodes a [${h.name}] from [json], the JSON at [path]; throws',
      )
      ..line(
        '/// [FormatException], saying where, for a value its schema does not',
      )
      ..line('/// admit.')
      ..line(
        "factory ${h.name}.fromJson(Object? json, [String path = r'\$']) =>",
      )
      ..line('    _decode(json, path);')
      ..line()
      ..line('static ${h.name} _decode(Object? json, String path) =>')
      ..line('    ${h.name}(${codec.decode(h.value, 'json', r'$path')});');
  }

  void field() {
    w
      ..line()
      ..line('/// The value.')
      ..line('final $type value;');
  }

  void toJson() {
    w
      ..line()
      ..line('/// This value as JSON.')
      ..line('Object? toJson() => ${codec.encode(h.value, 'value')};');
  }

  w
    ..doc(h.doc)
    ..deprecated(h.doc);
  switch (serializer) {
    case Serializer.plain || Serializer.equatable:
      w.block('final class ${h.name}${withMixin(serializer)} {', () {
        constructor();
        fromJson();
        field();
        toJson();
        if (serializer == Serializer.equatable) {
          writeProps(w, ['value']);
          return;
        }
        w
          ..line()
          ..line('@override')
          ..line('bool operator ==(Object other) =>')
          ..line(
            '    identical(this, other) || other is ${h.name} && '
            '${codec.equals(h.value, 'value', 'other.value')};',
          )
          ..line()
          ..line('@override')
          ..line(
            'int get hashCode => ${codec.hash(h.value, 'value')}.hashCode;',
          )
          ..line()
          ..line('@override')
          ..line("String toString() => '${dartStringBody(h.name)}(\$value)';");
      });
    case Serializer.freezed:
      w
        ..line(freezedAnnotation)
        ..block('abstract class ${h.name} with _\$${h.name} {', () {
          w
            ..line('/// Creates a [${h.name}] that holds [value].')
            ..block('const factory ${h.name}(', () {
              w
                ..line('/// The value.')
                ..line('$type value,');
            }, ') = _${h.name};')
            ..line()
            ..line('const ${h.name}._();');
          fromJson();
          toJson();
        });
  }
}
