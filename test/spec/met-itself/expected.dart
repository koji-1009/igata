class ReportValue {
  int? count;
}

typedef Report = Map<String, ReportValue>;

class Totals {
  required ReportValue total;
  Map<String, ReportValue> additionalProperties;
}

class Averages {
  required ReportValue average;
  Map<String, ReportValue> additionalProperties;
}

/// Both have the values of Report: that schema met with itself is it.
class Summary {
  required ReportValue total;
  required ReportValue average;
  Map<String, ReportValue> additionalProperties;
}
