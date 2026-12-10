/// A number a document says that a `double` does not hold as it is: one past
/// the range of a `double` (`1e400`), a nonzero one a `double` rounds to 0
/// (`1e-400`), or a fraction a `double` rounds to an integer
/// (`1.00000000000000000001`). It keeps the number's exact value, by which
/// it is an integer or not and equal to another or not; no Dart number holds
/// it (`jsonDecode` makes it another number).
final class ExactNumber {
  ExactNumber._(this.text, this._digits, this._exponent);

  /// The number [text] says, a decimal number in JSON or YAML notation;
  /// `null` for other text (YAML's `.inf` and `.nan`).
  static ExactNumber? parse(String text) {
    final match = _decimal.firstMatch(text);
    if (match == null) return null;
    final whole = match.group(2)!;
    final fraction = match.group(3) ?? '';
    var digits = BigInt.parse('0$whole$fraction');
    if (match.group(1) == '-') digits = -digits;
    final exponentText = match.group(4);
    // An exponent past any a document could mean only says it is huge or
    // tiny: clamped, it still says so.
    var exponent = exponentText == null
        ? 0
        : (int.tryParse(exponentText) ??
              (exponentText.startsWith('-') ? -_far : _far));
    exponent = exponent.clamp(-_far, _far) - fraction.length;
    if (digits == BigInt.zero) {
      exponent = 0;
    } else {
      final ten = BigInt.from(10);
      while (digits % ten == BigInt.zero) {
        digits ~/= ten;
        exponent++;
      }
    }
    return ExactNumber._(text, digits, exponent);
  }

  static const _far = 1 << 40;

  static final _decimal = RegExp(
    r'^([+-]?)(\d*)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$',
  );

  /// The number as the document writes it.
  final String text;

  /// The number is [_digits] × 10^[_exponent], [_digits] without trailing
  /// zeros (0 for zero, whose [_exponent] is 0).
  final BigInt _digits;
  final int _exponent;

  /// Whether it is an integer.
  bool get isInteger => _exponent >= 0;

  /// Whether it is 0.
  bool get isZero => _digits == BigInt.zero;

  /// Whether [other] is the same number, whatever their notations.
  bool equals(ExactNumber other) =>
      other._digits == _digits && other._exponent == _exponent;
}

/// The number [text] says, [value] being the `double` it parses to: [value]
/// where it is that number as far as kinds and values go (finite, 0 only
/// where [text] is, an integer only where [text] is) or [text] is not a
/// decimal number ([ExactNumber.parse]), else an [ExactNumber].
Object numberOf(String text, double value) {
  if (value.isFinite && value != value.truncateToDouble()) return value;
  final exact = ExactNumber.parse(text);
  if (exact == null) return value;
  if (!value.isFinite) return exact;
  return (value == 0 ? exact.isZero : exact.isInteger) ? value : exact;
}
