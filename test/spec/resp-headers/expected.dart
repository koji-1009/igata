class Color {
  required int r; // 'R'
  required int g; // 'G'
  required int b; // 'B'
}

class Tagged {
  int? id;
  Map<String, bool> additionalProperties;
}

/// Min items: `2`
class ListItemsResponse200XPair(int item1, String item2);

enum ListItemsResponse200XMode {
  fast('fast'),
  slow('slow'),
}

enum ListItemsResponse200XLevel {
  $1(1),
  $2(2),
}

enum ListItemsResponse200XFlag {
  true$(true),
}

enum ListItemsResponse200XScale {
  $0_5(0.5),
  $1(1),
}

sealed class IntOrString { // oneOf
  IntOrStringInt(int),
  IntOrStringString(String),
}

// GET /items
query listItems: ListItemsOperation -> ListItemsResult {
  /// items
  200 ListItemsResult200: List<String> (application/json) {
    /// Requests left.
    ///
    /// Minimum: `0`
    int? xRateLimit; // 'X-Rate-Limit'
    num? xRatio; // 'X-Ratio'
    required bool xDone; // 'X-Done'
    String? xRequestId; // 'X-Request-Id'
    List<int>? xIds; // 'X-Ids'
    List<List<int>>? xMatrix; // 'X-Matrix'
    /// Min items: `2`
    ListItemsResponse200XPair? xPair; // 'X-Pair'
    Color? xColor; // 'X-Color' explode
    Tagged? xTagged; // 'X-Tagged'
    Map<String, int>? xCounts; // 'X-Counts'
    ListItemsResponse200XMode? xMode; // 'X-Mode'
    ListItemsResponse200XLevel? xLevel; // 'X-Level'
    ListItemsResponse200XFlag? xFlag; // 'X-Flag'
    ListItemsResponse200XScale? xScale; // 'X-Scale'
    IntOrString? xEither; // 'X-Either'
    Color? xData; // 'X-Data' application/json
    String? xNote; // 'X-Note' text/plain
    Object? xRaw; // 'X-Raw' application/json
    Object? xAny; // 'X-Any'
    @Deprecated('deprecated by the API description')
    String? xOld; // 'X-Old'
    String? status2; // 'Status'
    String? when2; // 'When'
    String? maybeWhen2; // 'Maybe-When'
    String? etag;
    /// Next to $ref, it replaces the header's.
    String? xTrace; // 'X-Trace'
  }
  /// Headers without content.
  204 ListItemsResult204 {
    required String location; // 'Location'
  }
  /// A Content-Type header, in any case, is ignored.
  304 ListItemsResult304;
  /// missing
  404 ListItemsResult404 {
    int? xRateLimit; // 'X-Rate-Limit'
  }
  unexpected ListItemsResultUnexpected;
  other ListItemsResultOther;
  future ListItemsResultFuture;
  dataOrThrow: List<String>?;
  dataOrNull: List<String>?;
}

// HEAD /items
query headItems: HeadItemsOperation -> HeadItemsResult {
  /// The headers of a response to HEAD are read.
  200 HeadItemsResult200 {
    int? xTotal; // 'X-Total'
  }
  unexpected HeadItemsResultUnexpected;
  other HeadItemsResultOther;
  future HeadItemsResultFuture;
  dataOrThrow: void;
}
