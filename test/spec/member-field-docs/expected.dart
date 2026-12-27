sealed class Shape { // oneOf
  ShapeCircle,
  ShapeSquare,
  Line,
}

/// Circle
class ShapeCircle implements Shape {
  /// Kind
  ///
  /// The kind.
  ///
  /// Default: `"x"`
  /// Min length: `2`
  /// Max length: `8`
  @Deprecated('deprecated by the API description')
  String? kind;
  required num r;
}

/// Square
class ShapeSquare implements Shape {
  /// Kind
  ///
  /// The kind.
  ///
  /// Default: `"x"`
  /// Max length: `8`
  @Deprecated('deprecated by the API description')
  String? kind;
  required num side;
}

class Line implements Shape, Drawing, Curve {
  String? kind;
  required num length;
}

sealed class Drawing { // oneOf
  Line,
  Arc,
}

class Arc implements Drawing, Curve {
  /// Of an arc.
  String? kind;
  required num angle;
}

sealed class Curve { // oneOf
  Line,
  Arc,
}

typedef OwnCurve = Curve;

sealed class NamedCurve { // oneOf
  NamedCurveObject1,
  NamedCurveObject2,
}

class NamedCurveObject1 implements NamedCurve {
  String? name;
  /// Of a curve.
  String? kind;
  required num length;
}

class NamedCurveObject2 implements NamedCurve {
  String? name;
  /// Of a curve.
  String? kind;
  required num angle;
}

sealed class Described { // anyOf
  DescribedObject1,
  DescribedObject2,
}

class DescribedObject1 implements Described {
  /// Outer.
  String get kind => 'a';
  required String a;
}

class DescribedObject2 implements Described {
  /// Outer.
  String? kind;
  required String b;
}

sealed class Device { // oneOf
  DevicePhone,
  DeviceTablet,
}

/// Phone
class DevicePhone implements Device {
  /// The name.
  String? name;
  required String number;
  String? id;
}

/// Tablet
class DeviceTablet implements Device {
  /// The name.
  String? name;
  required num size;
}

sealed class DeviceInput { // oneOf
  DeviceInputPhone,
  DeviceInputTablet,
}

/// Phone
class DeviceInputPhone implements DeviceInput {
  /// The name.
  String? name;
  required String number;
}

/// Tablet
class DeviceInputTablet implements DeviceInput {
  /// The name.
  String? name;
  required num size;
}
