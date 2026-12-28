/// The object facet of a schema's own keywords, read from the document.
library;

import '../../loader/document.dart';
import '../patterns.dart';
import '../semantics_ir.dart';
import '../values.dart';
import 'evaluations.dart';
import 'keywords.dart';

/// The object facet of the keywords [m] of the schema at [node]: its
/// properties, the keys its patterns name, what `additionalProperties` or
/// `unevaluatedProperties` gives the others, its counts and its
/// `propertyNames`. [perPart] says whether the schema, one with an
/// `unevaluatedProperties`, is read part by part (`Analyzer`), which decides
/// what is left to it.
ObjectFacet objectFacet(
  Evaluations evaluations,
  Node node,
  Map<String, Object?> m, {
  required bool perPart,
}) {
  final document = evaluations.document;
  final version = document.version;
  final properties = <String, PropertyFacet>{};
  final props = m['properties'];
  if (props is Map<String, Object?>) {
    final propsNode = node.child('properties');
    for (final name in props.keys) {
      properties[name] = PropertyFacet([propsNode.child(name)]);
    }
  }
  final required = <String>{};
  final req = m['required'];
  if (req is List<Object?>) {
    for (final r in req) {
      if (r is String) required.add(r);
    }
  }
  final patterns = <(String, Node)>[];
  // The keys a pattern of fixed text names ([fixedTexts]) that no
  // property declares, in the order of the patterns.
  final named = <String>[];
  final pp = m['patternProperties'];
  if (version.isJsonSchema && pp is Map<String, Object?>) {
    final ppNode = node.child('patternProperties');
    for (final key in pp.keys) {
      patterns.add((key, ppNode.child(key)));
      for (final text in fixedTexts(key) ?? const <String>[]) {
        if (!properties.containsKey(text) && !named.contains(text)) {
          named.add(text);
        }
      }
    }
  }
  // A property a pattern matches has its value too; one whose pattern
  // Dart cannot read gives it none.
  if (patterns.isNotEmpty) {
    for (final MapEntry(key: name, value: property) in properties.entries) {
      final matches = [
        for (final (pattern, _) in patterns) patternMatches(pattern, name),
      ];
      if (matches.contains(null)) continue;
      for (final (i, (_, s)) in patterns.indexed) {
        if (matches[i]!) property.schemas.add(s);
      }
    }
  }
  // A key a pattern names is a property, of the patterns that match it,
  // and the pattern keys no other.
  for (final key in named) {
    properties[key] = PropertyFacet([
      for (final (pattern, s) in patterns)
        if (patternMatches(pattern, key) == true) s,
    ]);
  }
  patterns.removeWhere((p) => fixedTexts(p.$1) != null);
  List<Node>? additional;
  var closed = false;
  // unevaluatedProperties is additionalProperties where nothing next to
  // it evaluates ([Evaluations.unevaluated]).
  final apKey = m.containsKey('additionalProperties')
      ? 'additionalProperties'
      : evaluations.unevaluated(m, 'unevaluatedProperties') != null
      ? 'unevaluatedProperties'
      : null;
  // A value that is no schema admits every value, as `true` does.
  final ap = apKey == null ? null : m[apKey];
  if (ap == false) {
    if (patterns.isEmpty) closed = true;
  } else if (ap is Map<String, Object?> && !isEmptySchema(ap)) {
    additional = [node.child(apKey!)];
  } else if (apKey != null) {
    additional = const [];
  }
  List<Node>? unevaluated;
  var evaluatesRest = false;
  if (version.isJsonSchema &&
      apKey == null &&
      m.containsKey('unevaluatedProperties')) {
    // Next to the applicators that evaluate for it, it types the keys
    // none of them evaluates, once they are met (`ObjectFacet.evaluatedBy`).
    final unread = asksOfRest(m['unevaluatedProperties'])
        ? evaluations.unreadKeys(node, perPart: perPart)
        : null;
    if (unread != null) {
      // It says nothing of the keys, but evaluates them.
      evaluatesRest = true;
      document.diagnostics.warn(
        node.child('unevaluatedProperties').at,
        'unevaluatedProperties is ignored: which keys are left to it '
        'depends on $unread',
        by: node,
      );
    }
    // One that admits every value keeps the keys left in a map.
    unevaluated = unread == null ? [node.child('unevaluatedProperties')] : null;
  }
  final min = countOf(m['minProperties']);
  final max = countOf(m['maxProperties']);
  return keyless(
    ObjectFacet(
      properties: properties,
      required: required,
      additional: additional,
      unevaluated: unevaluated,
      evaluatesRest: evaluatesRest,
      closed: closed,
      allowed: closed ? properties.keys.toSet() : null,
      patterns: patterns,
      closedBeyondPatterns: ap == false && patterns.isNotEmpty,
      hasPropertiesKeyword: props is Map<String, Object?>,
      minProperties: min,
      minPropertiesAt: min == null ? null : node.child('minProperties'),
      maxProperties: max,
      maxPropertiesAt: max == null ? null : node.child('maxProperties'),
      names: asksOfNames(m['propertyNames'], version)
          ? [node.child('propertyNames')]
          : const [],
    ),
  );
}
