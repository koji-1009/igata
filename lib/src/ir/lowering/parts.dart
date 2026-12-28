/// What of a multipart body's schema is bytes: binary content, lists of
/// it, and the objects and unions with a part that has some.
library;

import '../analyzer.dart';
import '../semantics_ir.dart';
import 'object_keys.dart';
import 'view.dart';

/// Reads which parts of a multipart body are bytes.
final class Parts(
  /// The analyzer.
  final Analyzer analyzer,

  /// The keys of objects.
  final ObjectKeys keys,
) {
  /// Whether [p] is binary content (`format: binary` strings).
  bool isBinary(Info p) {
    final info = p.alias == null ? p : analyzer.analyze(p.alias!);
    return (info.binary || p.binary) &&
        info.effectiveKinds & ~Kind.nul == Kind.string;
  }

  /// Whether [p] is an array of binary content.
  bool isBinaryList(Info p) {
    final info = p.alias == null ? p : analyzer.analyze(p.alias!);
    final array = info.array;
    if (array == null ||
        info.effectiveKinds & ~Kind.nul != Kind.array ||
        array.items.isEmpty ||
        array.prefix.isNotEmpty) {
      return false;
    }
    return isBinary(analyzer.meetNodes(array.items.first, array.items));
  }

  /// Whether [p], an item of a multipart body that is an array, one part, has
  /// bytes: binary content, or a union with a member that has.
  bool itemHasBytes(Info p) {
    if (isBinary(p)) return true;
    final info = p.alias == null ? p : analyzer.analyze(p.alias!);
    final union = info.union;
    return union != null && union.variants.any((v) => itemHasBytes(v.info));
  }

  /// Whether [info], a multipart body or a member of one, is an object with
  /// a part in [view] that has bytes.
  bool bodyHasBytes(Info info, View view) {
    final target = info.alias == null ? info : analyzer.analyze(info.alias!);
    return target.object != null &&
        target.effectiveKinds & ~Kind.nul == Kind.object &&
        partsHaveBytes(target, keys.inView(target, view));
  }

  /// Whether a part of the object [info] (the property of one of
  /// [partKeys], or another key's) has bytes.
  bool partsHaveBytes(Info info, List<String> partKeys) {
    final object = info.object!;
    for (final key in partKeys) {
      final property = object.properties[key];
      if (property != null && hasBytes(analyzer.propertyInfo(property))) {
        return true;
      }
    }
    final additional = object.additional;
    if (additional != null &&
        additional.isNotEmpty &&
        hasBytes(analyzer.meetNodes(additional.first, additional))) {
      return true;
    }
    return object.patterns.any((p) => hasBytes(analyzer.analyze(p.$2)));
  }

  /// Whether [info] as a part has bytes: binary content, a list of it, or a
  /// union with a member that has. (A union that is its own member, which
  /// no Dart type says, is an error before.)
  bool hasBytes(Info info) {
    if (isBinary(info) || isBinaryList(info)) return true;
    final target = info.alias == null ? info : analyzer.analyze(info.alias!);
    final union = target.union;
    if (union == null) return false;
    return union.variants.any((v) => hasBytes(v.info));
  }
}
