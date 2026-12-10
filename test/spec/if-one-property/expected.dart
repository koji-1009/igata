class Measure {
  required StringOrInt v;
  String? unit;
  Map<String, String> additionalProperties;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

class Reading {
  /// Min length: `1`
  required String v;
}

class Gauge {
  required num v;
}

sealed class Sensor { // oneOf
  SensorObject1,
  SensorObject2,
}

class SensorObject1 implements Sensor {
  required String v;
  SensorObject1Unit? unit;
}

enum SensorObject1Unit {
  text('text'),
}

class SensorObject2 implements Sensor {
  required int v;
  String? unit;
}
