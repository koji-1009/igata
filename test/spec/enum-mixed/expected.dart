enum Mixed {
  a('a'),
  $1(1),
  $0(0),
  $1_5(1.5),
  $10000000000_0(10000000000.0),
  true$(true),
}

enum Exponents {
  $0_1(0.1),
  $1eMinus7(1e-7),
  minus2_5eMinus9(-2.5e-9),
  $1_5e300(1.5e+300),
  $0_0(0.0),
}

enum Ratio {
  $0_5(0.5),
  full(1.5),
}
