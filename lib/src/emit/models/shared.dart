/// What the declarations of the models library write alike: typedefs seen
/// through, the freezed annotation, `with Equatable`, `props` and
/// `implements`.
library;

import '../../ir/nominal_ir.dart';
import '../../options.dart';
import '../code_writer.dart';

/// Whether [type] is `Never`, as written or through a typedef.
bool isNever(DartType type) => switch (throughAliases(type)) {
  NeverType(nullable: false) => true,
  _ => false,
};

/// The type a typedef [type] names, or [type].
DartType throughAliases(DartType type) => switch (type) {
  RefType(decl: AliasDecl(:final target), :final nullable) => throughAliases(
    nullable ? target.asNullable : target,
  ),
  _ => type,
};

/// The annotation of a freezed class: freezed writes no JSON.
const freezedAnnotation = '@Freezed(fromJson: false, toJson: false)';

/// ` with Equatable` under equatable, else nothing.
String withMixin(Serializer serializer) =>
    serializer == Serializer.equatable ? ' with Equatable' : '';

/// Writes `Equatable`'s `props`, the values [names] (expressions) of a
/// class, by which it compares and hashes them, lists and maps by content,
/// and writes them.
void writeProps(CodeWriter w, List<String> names) {
  w
    ..line()
    ..line('@override')
    ..line(
      names.isEmpty
          ? 'List<Object?> get props => const [];'
          : 'List<Object?> get props => [${names.join(', ')}];',
    );
}

/// ` implements A, B` for the [unions] a declaration is a variant of.
String implementsClause(List<UnionDecl> unions) =>
    unions.isEmpty ? '' : ' implements ${unions.map((u) => u.name).join(', ')}';
