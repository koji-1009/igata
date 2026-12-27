/// Bounds are not typed: the integers between them are int.
///
/// Minimum: `1`
/// Maximum: `5`
typedef Range = int;

/// Exclusive minimum: `0`
/// Exclusive maximum: `4`
typedef Exclusive = int;

/// Minimum: `-2`
/// Maximum: `1`
typedef Negative = int;

/// The integers between fractional bounds.
///
/// Minimum: `0.5`
/// Maximum: `3.5`
typedef Fractional = int;

/// Exclusive bounds between integers leave none out.
///
/// Exclusive minimum: `0.5`
/// Exclusive maximum: `3.5`
typedef FractionalExclusive = int;

/// The tighter of maximum and exclusiveMaximum applies.
///
/// Minimum: `1`
/// Maximum: `10`
/// Exclusive maximum: `5`
typedef TighterExclusive = int;

/// Bounds in exponent notation are read exactly.
///
/// Minimum: `98`
/// Maximum: `100.0`
typedef Exponents = int;

/// Minimum: `9999999998`
/// Maximum: `10000000000.0`
typedef LargeExponent = int;

/// Minimum: `0`
/// Maximum: `10`
/// Multiple of: `5`
typedef Step = int;

/// A finite set of numbers between bounds is num too.
///
/// Minimum: `0`
/// Maximum: `1`
/// Multiple of: `0.25`
typedef DecimalStep = num;

/// The integers that are multiples of 1.5.
///
/// Minimum: `0`
/// Maximum: `7`
/// Multiple of: `1.5`
typedef WholeDecimalStep = int;

/// A step in exponent notation is read exactly too.
///
/// Minimum: `0`
/// Maximum: `300`
/// Multiple of: `100.0`
typedef Hundreds = num;

/// Where one number is left, it is an enum of it.
enum OpenStep {
  $0_5(0.5),
}

/// Any number between bounds is num.
///
/// Minimum: `0`
/// Maximum: `1`
typedef NoStep = num;

/// Bounds past what a double holds exactly are int too.
///
/// Minimum: `9007199254740993`
/// Maximum: `9007199254750993`
typedef Unsafe = int;

enum Listed {
  $2(2),
}

typedef Empty = Never;

/// Minimum: `0`
typedef Unbounded = int;

/// Without type, the numbers are those the keywords for numbers admit, and the other kinds pass.
///
/// Minimum: `0`
/// Maximum: `1`
/// Multiple of: `0.5`
typedef Typeless = Object?;
