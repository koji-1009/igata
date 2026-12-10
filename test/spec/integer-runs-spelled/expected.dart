/// Bounds are no enum: the integers between them are int.
///
/// Minimum: `-100`
/// Maximum: `0`
typedef SignalStrength = int;

/// So from 0.
///
/// Minimum: `0`
/// Maximum: `59`
typedef Second = int;

/// So between bounds of the same first digit.
///
/// Minimum: `120`
/// Maximum: `180`
typedef Tempo = int;

/// An enum lists each integer, in a row or not, beside values of other kinds.
enum Level {
  off('off'),
  $1(1),
  $2(2),
  $3(3),
  $4(4),
  $5(5),
  $6(6),
  $7(7),
  $8(8),
  $9(9),
  $10(10),
  $11(11),
  $12(12),
  $13(13),
  $14(14),
  $15(15),
  $16(16),
  $17(17),
  $18(18),
  $19(19),
  $20(20),
  $21(21),
  $22(22),
  $23(23),
  $24(24),
  $25(25),
  $26(26),
  $27(27),
  $28(28),
  $29(29),
  $30(30),
  $31(31),
  $32(32),
  $33(33),
  $34(34),
  $35(35),
  $36(36),
  $37(37),
  $38(38),
  $39(39),
  $40(40),
}

/// -0 is the integer 0.
enum NegativeZero {
  $0(0),
  $1(1),
  $2(2),
  $3(3),
  $4(4),
  $5(5),
  $6(6),
  $7(7),
  $8(8),
  $9(9),
  $10(10),
  $11(11),
  $12(12),
  $13(13),
  $14(14),
  $15(15),
  $16(16),
  $17(17),
  $18(18),
  $19(19),
  $20(20),
  $21(21),
  $22(22),
  $23(23),
  $24(24),
  $25(25),
  $26(26),
  $27(27),
  $28(28),
  $29(29),
  $30(30),
  $31(31),
  $32(32),
  $33(33),
  $34(34),
  $35(35),
  $36(36),
  $37(37),
  $38(38),
  $39(39),
  $40(40),
}

/// Integers past those a double holds exactly keep their value.
enum Huge {
  $9007199254740993(9007199254740993),
  $9007199254740994(9007199254740994),
  $9007199254740995(9007199254740995),
  $9007199254740996(9007199254740996),
  $9007199254740997(9007199254740997),
  $9007199254740998(9007199254740998),
  $9007199254740999(9007199254740999),
  $9007199254741000(9007199254741000),
  $9007199254741001(9007199254741001),
  $9007199254741002(9007199254741002),
  $9007199254741003(9007199254741003),
  $9007199254741004(9007199254741004),
}

/// Bounds below 0 are int too.
///
/// Minimum: `-20`
/// Maximum: `-1`
typedef Floor = int;

/// So across first digits.
///
/// Minimum: `150`
/// Maximum: `289`
typedef Rate = int;

/// So in a short range.
///
/// Minimum: `1000`
/// Maximum: `1005`
typedef CloseCode = int;

/// Where no value has a fraction, numbers written with a zero fraction are int.
enum Score {
  $1(1),
  $2(2),
  $3(3),
  $4(4),
  $5(5),
  $6(6),
  $7(7),
  $8(8),
  $9(9),
  $10(10),
}

/// Bounds on array items are int too.
typedef DaysOfMonth = List<int>;
