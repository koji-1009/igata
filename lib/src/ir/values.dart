/// Values a schema lists, and media types, as the generator reads them.
library;

import 'package:http_parser/http_parser.dart';

import '../loader/document.dart';
import '../loader/exact_number.dart';

/// What the schema's own keywords for values of one kind (bounds, lengths,
/// counts of items, `pattern`, `multipleOf`) admit, or `null` where it has
/// none of them.
bool Function(Object?)? valueCheck(Map<String, Object?> s, OasVersion version) {
  const keywords = [
    'minLength',
    'maxLength',
    'pattern',
    'minimum',
    'maximum',
    'exclusiveMinimum',
    'exclusiveMaximum',
    'multipleOf',
    'minItems',
    'maxItems',
  ];
  if (!keywords.any(s.containsKey)) return null;
  return admitting(s, version);
}

/// Whether a value passes the schema's own keywords for its kind.
bool Function(Object?) admitting(Map<String, Object?> s, OasVersion version) {
  final minLength = countOf(s['minLength']) ?? 0;
  final maxLength = countOf(s['maxLength']);
  final pattern = s['pattern'];
  final low = _bound(s, 'minimum', 'exclusiveMinimum', version, 1);
  final high = _bound(s, 'maximum', 'exclusiveMaximum', version, -1);
  final m = s['multipleOf'];
  final step = m is num ? _Decimal.of(m) : null;
  final minItems = countOf(s['minItems']) ?? 0;
  final maxItems = countOf(s['maxItems']);
  if (minLength == 0 &&
      maxLength == null &&
      pattern is! String &&
      low == null &&
      high == null &&
      step == null &&
      minItems == 0 &&
      maxItems == null) {
    return (_) => true;
  }
  final re = pattern is String ? _regExp(pattern) : null;
  bool beyond(_Decimal n, _Bound? b, int sign) {
    if (b == null) return false;
    final order = n.compareTo(b.at) * sign;
    return order < 0 || (order == 0 && b.open);
  }

  return (v) {
    if (v is String) {
      final length = v.runes.length;
      if (length < minLength) return false;
      if (maxLength != null && length > maxLength) return false;
      return re == null || re.hasMatch(v);
    }
    if (v is num) {
      final n = _Decimal.of(v);
      if (beyond(n, low, 1) || beyond(n, high, -1)) return false;
      return step == null || n.isMultipleOf(step);
    }
    if (v is List<Object?>) {
      return v.length >= minItems && (maxItems == null || v.length <= maxItems);
    }
    return true;
  };
}

/// Whether the schema's own keywords for values of one kind (bounds,
/// lengths, `pattern`, `multipleOf`) let any value of it pass: a string
/// (not where no length is between `minLength` and `maxLength`, nor where
/// `maxLength` is 0 and they reject the empty string), a number (not where
/// none between the bounds is a multiple of a positive `multipleOf`), and
/// an integer.
({bool strings, bool numbers, bool integers}) passing(
  Map<String, Object?> s,
  OasVersion version,
) {
  final minLength = countOf(s['minLength']) ?? 0;
  final maxLength = countOf(s['maxLength']);
  final strings =
      maxLength == null ||
      (minLength <= maxLength && (maxLength > 0 || admitting(s, version)('')));
  return (
    strings: strings,
    numbers: _between(s, version, integers: false).any,
    integers: _between(s, version, integers: true).any,
  );
}

/// The one number the bounds and `multipleOf` of [s] admit, of the integers
/// alone where [integers], as the JSON parser reads its text (a `double`,
/// or an [ExactNumber] where none holds it); `null` where they admit none or
/// several.
Object? onlyNumber(
  Map<String, Object?> s,
  OasVersion version, {
  required bool integers,
}) => switch (_between(s, version, integers: integers).one) {
  (final digits, final scale) => numberOf(
    '${digits}e-$scale',
    double.parse('${digits}e-$scale'),
  ),
  null => null,
};

/// Whether the bounds and `multipleOf` of [s] let any number pass, of the
/// integers alone where [integers], and the one that passes where it is
/// the only one: its digits × 10^-scale.
({bool any, (BigInt, int)? one}) _between(
  Map<String, Object?> s,
  OasVersion version, {
  required bool integers,
}) {
  final low = _bound(s, 'minimum', 'exclusiveMinimum', version, 1);
  final high = _bound(s, 'maximum', 'exclusiveMaximum', version, -1);
  if (low == null || high == null) return (any: true, one: null);
  final m = s['multipleOf'];
  final step = m is num && (m is int || m.isFinite) && m > 0
      ? _Decimal.of(m)
      : null;
  var scale = low.at.scale > high.at.scale ? low.at.scale : high.at.scale;
  if (step != null && step.scale > scale) scale = step.scale;
  final ten = BigInt.from(10);
  BigInt at(_Decimal d) => d.digits * ten.pow(scale - d.scale);
  final l = at(low.at);
  final h = at(high.at);
  // The values are the multiples of [unit], at [scale].
  var unit = step == null ? null : at(step);
  if (integers) {
    final one = ten.pow(scale);
    unit = unit == null ? one : unit * one ~/ unit.gcd(one);
  }
  if (unit == null) {
    final one = l == h && !low.open && !high.open;
    return (any: l < h || one, one: one ? (l, scale) : null);
  }
  // The least multiple of unit from l, past it where l is open, and the next.
  var k = -((-l - (-l) % unit) ~/ unit);
  if (low.open && k * unit == l) k += BigInt.one;
  final x = k * unit;
  bool passes(BigInt y) => y < h || (y == h && !high.open);
  final any = passes(x);
  return (any: any, one: any && !passes(x + unit) ? (x, scale) : null);
}

/// Whether the ECMA-262 [pattern] matches [text]; `null` where Dart cannot
/// read it.
bool? patternMatches(String pattern, String text) =>
    _regExp(pattern)?.hasMatch(text);

final Map<String, RegExp?> _compiled = {};

RegExp? _regExp(String pattern) => _compiled.putIfAbsent(pattern, () {
  try {
    return RegExp(pattern, unicode: true);
  } on FormatException {
    return null;
  }
});

/// The count [n] says (`minLength`, `maxProperties`, …): a non-negative
/// integer, or `null`.
int? countOf(Object? n) {
  if (n is int && n >= 0) return n;
  if (n is double && n.isFinite && n >= 0 && n == n.truncateToDouble()) {
    return n.toInt();
  }
  return null;
}

final class _Bound(final _Decimal at, final bool open);

_Bound? _bound(
  Map<String, Object?> s,
  String inclusive,
  String exclusive,
  OasVersion version,
  int sign,
) {
  _Bound? bound(String key, bool open) {
    final n = s[key];
    return n is num && (n is int || n.isFinite)
        ? _Bound(_Decimal.of(n), open)
        : null;
  }

  if (!version.isJsonSchema) return bound(inclusive, s[exclusive] == true);
  final closed = bound(inclusive, false);
  final open = bound(exclusive, true);
  if (open == null) return closed;
  return closed != null && closed.at.compareTo(open.at) * sign > 0
      ? closed
      : open;
}

/// A number exactly as its shortest decimal text says: digits × 10^-scale.
final class _Decimal(final BigInt digits, final int scale) {
  factory of(num n) {
    final text = n is int ? '$n' : _plain(n as double);
    final match = RegExp(r'^(-?\d+)(?:\.(\d+))?(?:[eE]([+-]?\d+))?$')
        .firstMatch(text)!;
    final whole = match.group(1)!;
    final frac = match.group(2) ?? '';
    final exp = int.parse(match.group(3) ?? '0');
    final scale = frac.length - exp;
    final digits = BigInt.parse('$whole$frac');
    return scale >= 0
        ? _Decimal(digits, scale)
        : _Decimal(digits * BigInt.from(10).pow(-scale), 0);
  }

  static String _plain(double d) => d.toString();

  (BigInt, BigInt) _aligned(_Decimal other) {
    final s = scale > other.scale ? scale : other.scale;
    return (
      digits * BigInt.from(10).pow(s - scale),
      other.digits * BigInt.from(10).pow(s - other.scale),
    );
  }

  int compareTo(_Decimal other) {
    final (x, y) = _aligned(other);
    return x.compareTo(y);
  }

  bool isMultipleOf(_Decimal m) {
    final (x, y) = _aligned(m);
    return y <= BigInt.zero || x % y == BigInt.zero;
  }
}

/// How a media type's content is read and written.
enum MediaKind {
  /// JSON (`application/json`, `+json`), and ranges that name no
  /// representation (`*/*`, `application/*`): its schema.
  json,

  /// JSON Lines (`application/jsonl`, `application/x-ndjson`): a stream of
  /// JSON values, one per line.
  jsonLines,

  /// JSON text sequences (`application/json-seq`, `+json-seq`): a stream of
  /// JSON values, each after a record separator.
  jsonSeq,

  /// `text/event-stream`: a stream of events, in a response.
  events,

  /// `text/*`, `application/xml`, `+xml`: a string.
  text,

  /// `application/x-www-form-urlencoded`.
  form,

  /// `multipart/*`.
  multipart,

  /// Anything else, other ranges (`image/*`) included: bytes.
  binary,
}

/// The media type's [MediaKind]; [mediaType] is one ([isMediaType]).
MediaKind mediaKind(String mediaType) {
  final mt = essence(mediaType);
  if (mt == 'application/json' || mt.endsWith('+json')) return MediaKind.json;
  if (mt == '*/*' || mt == 'application/*') return MediaKind.json;
  if (mt == 'application/jsonl' || mt == 'application/x-ndjson') {
    return MediaKind.jsonLines;
  }
  if (mt == 'application/json-seq' || mt.endsWith('+json-seq')) {
    return MediaKind.jsonSeq;
  }
  if (mt == 'text/event-stream') return MediaKind.events;
  if (mt.startsWith('text/') ||
      mt == 'application/xml' ||
      mt.endsWith('+xml')) {
    return MediaKind.text;
  }
  if (mt == 'application/x-www-form-urlencoded') return MediaKind.form;
  if (mt.startsWith('multipart/')) return MediaKind.multipart;
  return MediaKind.binary;
}

/// Whether [text] is a media type, or a range of them (`image/*`), as HTTP
/// writes one: `type/subtype`, then its parameters.
bool isMediaType(String text) {
  try {
    MediaType.parse(text);
    return true;
  } on FormatException {
    return false;
  }
}

/// The media type, one ([isMediaType]), without parameters, in lower case.
String essence(String mediaType) => MediaType.parse(mediaType).mimeType;

/// Whether a `contentMediaType`, a media type ([isMediaType]), names binary
/// content.
bool isBinaryMediaType(String mediaType) =>
    mediaKind(mediaType) == MediaKind.binary;
