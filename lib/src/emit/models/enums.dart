/// An enum of the values a schema lists.
library;

import '../../ir/nominal_ir.dart';
import '../../ir/semantics_ir.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'shared.dart';

/// Writes [e], an enum.
void writeEnum(CodeWriter w, Codec codec, EnumDecl e) {
  w
    ..doc(e.doc)
    ..deprecated(e.doc);
  w.block('enum ${e.name}${implementsClause(e.unions)} {', () {
    for (var i = 0; i < e.values.length; i++) {
      final v = e.values[i];
      final last = i == e.values.length - 1;
      w.line('${v.name}(${dartValue(v.json)})${last ? ';' : ','}');
    }
    w
      ..line()
      ..line('const ${e.name}(this.json);')
      ..line()
      ..line('/// The value as JSON.')
      ..line('final ${e.valueType} json;')
      ..line()
      ..line(
        '/// Decodes a [${e.name}] from [json], the JSON at [path]; throws',
      )
      ..line(
        '/// [FormatException], saying where, for a value it does not list.',
      )
      ..line(
        "factory ${e.name}.fromJson(Object? json, [String path = r'\$']) =>",
      )
      ..line('    _decode(json, path);')
      ..line();
    codec.use('_fail');
    w.block('static ${e.name} _decode(Object? json, String path) {', () {
      final equal = e.valueType == 'Object'
          ? '_deepEquals(value.json, json)'
          : 'value.json == json';
      w
        ..block('for (final value in values) {', () {
          w.line('if ($equal) return value;');
        })
        ..line(
          "throw _fail(json, path, ${dartString('one of ${e.values.map((v) => jsonText(v.json)).join(', ')}')});",
        );
    });
    w
      ..line()
      ..line('/// This value as JSON.');
    if (e.unions.isNotEmpty) w.line('@override');
    w.line('${e.valueType} toJson() => json;');
  });
}
