/// What a file's text says before its references are read: its value, its
/// OpenAPI version, its base URI; and URI references as a document writes
/// them.
library;

import '../diagnostics.dart';
import 'json_parser.dart';
import 'nodes.dart';
import 'yaml_loader.dart';

/// The value of [text] (JSON when it starts with `{` or is blank, else
/// YAML), its locations written with [label]. Throws [GenerateError].
Object? parseDocumentText(String text, String label, Diagnostics diagnostics) {
  // A byte order mark before the text is not part of it.
  final source = text.startsWith('\u{FEFF}') ? text.substring(1) : text;
  final trimmed = source.trimLeft();
  final json = trimmed.isEmpty || trimmed.startsWith('{');
  try {
    if (json) return parseJson(source);
    return parseYaml(
      source,
      (at, message) => diagnostics.warn('$label$at', message),
    );
  } on JsonSyntaxError catch (e) {
    throw GenerateError(
      label.isEmpty ? '${e.line}:${e.column}' : '$label:${e.line}:${e.column}',
      e.message,
    );
  }
}

/// The OpenAPI version the document [root] states. Throws [GenerateError].
OasVersion readVersion(Map<String, Object?> root) {
  if (root.containsKey('swagger')) {
    throw const GenerateError(
      '#/swagger',
      'Swagger 2.0 is not supported (convert it to OpenAPI 3.x first)',
    );
  }
  final openapi = root['openapi'];
  if (!root.containsKey('openapi')) {
    throw const GenerateError('#', 'missing openapi version field');
  }
  if (openapi is! String) {
    throw const GenerateError('#/openapi', 'openapi must be a string');
  }
  final match = RegExp(r'^3\.([012])\.\d+(-.+)?$').firstMatch(openapi);
  if (match == null) {
    throw GenerateError(
      '#/openapi',
      'unsupported OpenAPI version "$openapi" (3.0.x, 3.1.x or 3.2.x required)',
    );
  }
  return switch (match.group(1)) {
    '0' => OasVersion.v30,
    '1' => OasVersion.v31,
    _ => OasVersion.v32,
  };
}

/// The base URI of the file [url] whose value is [root] (labelled [label]
/// in locations): its `$self` (3.2), resolved against [url], or [url].
/// Throws [GenerateError] for a `$self` that is not a URI reference.
Uri selfOf(OasVersion version, Object? root, Uri url, String label) {
  if (version != OasVersion.v32 ||
      root is! Map<String, Object?> ||
      !root.containsKey(r'$self')) {
    return url;
  }
  final at = '$label#/\$self';
  const message = r'$self must be a URI reference';
  final self = root[r'$self'];
  if (self is! String) throw GenerateError(at, message);
  try {
    return url.resolveUri(uriReference(self, at, r'$self')).removeFragment();
  } on GenerateError {
    throw GenerateError(at, message);
  }
}

/// The resource the `$id` [id] names, resolved against [base]; `null` for
/// one that is not a URI reference.
Uri? idUri(Object? id, Uri base) {
  if (id is! String) return null;
  try {
    return base.resolveUri(uriReference(id, '', r'$id')).removeFragment();
  } on GenerateError {
    return null;
  }
}

/// A `%` without two hex digits after it.
final _lonePercent = RegExp('%(?![0-9A-Fa-f]{2})');

/// [text], the [what] at [at], as a URI reference. Throws [GenerateError]
/// where it is none, or its percent-encoding is malformed.
Uri uriReference(String text, String at, String what) {
  final Uri uri;
  try {
    uri = Uri.parse(text);
  } on FormatException {
    throw GenerateError(at, '$what is not a URI reference: $text');
  }
  // `Uri.parse` takes a `%` without two hex digits after it for itself.
  if (_lonePercent.hasMatch(text)) {
    throw GenerateError(at, '$what has a malformed percent-encoding: $text');
  }
  try {
    Uri.decodeComponent(uri.path);
    Uri.decodeComponent(uri.fragment);
  } on FormatException {
    throw GenerateError(at, '$what has a malformed percent-encoding: $text');
  }
  return uri;
}

/// The file [url] as written in locations: relative to the document
/// [main].
String relativeName(Uri url, Uri main) {
  final mainPath = main.pathSegments;
  if (url.scheme == main.scheme && url.scheme == 'file') {
    final segments = url.pathSegments;
    var common = 0;
    while (common < segments.length - 1 &&
        common < mainPath.length - 1 &&
        segments[common] == mainPath[common]) {
      common++;
    }
    final up = mainPath.length - 1 - common;
    return [
      for (var i = 0; i < up; i++) '..',
      ...segments.skip(common),
    ].join('/');
  }
  return '$url';
}
